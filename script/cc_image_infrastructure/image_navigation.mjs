// Strict resource observation; no failures are ignored, retried or reclassified.
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { createServer } from 'node:http';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const asset = url => /\.(js|css|woff2?|ttf)$/.test(url.pathname);
export function observeImageAssets(page, failures) {
  page.on('response', response => {
    const url = new URL(response.url());
    if (response.status() >= 400 && asset(url))
      failures.push({ path: url.pathname, kind: 'http', status: response.status() });
  });
  page.on('requestfailed', request => {
    const url = new URL(request.url());
    if (asset(url))
      failures.push({
        path: url.pathname,
        kind: 'requestfailed',
        error: request.failure()?.errorText || 'unknown',
      });
  });
}
export function globalCallCenterLink(page, accountId) {
  assert.match(String(accountId), /^[1-9][0-9]*$/);
  return page.locator(
    `aside a[href="/app/accounts/${accountId}/contact-center/operacao"]:not([data-contact-center-destination])`
  );
}
export async function closeGlobalMobileSidebar(page) {
  const launcher = page.locator('#mobile-sidebar-launcher');
  assert.equal(await launcher.count(), 1);
  const open = (await launcher.getAttribute('class')).split(/\s+/)
    .some(value => ['ltr:translate-x-48', 'rtl:-translate-x-48'].includes(value));
  if (open) await launcher.locator('button').click();
  await page.waitForFunction(() => {
    const node = document.getElementById('mobile-sidebar-launcher');
    return node && !node.classList.contains('ltr:translate-x-48') && !node.classList.contains('rtl:-translate-x-48');
  }, undefined, { timeout: 5000 });
}
export function nativeLoginDelay(attempts, now) {
  assert.ok(Number.isFinite(now));
  assert.ok(attempts.every((time, index) => Number.isFinite(time) && time <= now && (!index || time >= attempts[index - 1])));
  const recent = attempts.filter(time => now - time < 300000);
  return recent.length < 5 ? 0 : Math.max(0, recent[recent.length - 5] + 301000 - now);
}
export async function paceNativeLogin(attempts) {
  let remaining;
  while ((remaining = nativeLoginDelay(attempts, performance.now())) > 0) {
    const wait = Math.min(remaining, 60000);
    console.log(JSON.stringify({ respecting_native_login_window: true, wait_ms: wait, rate_limit_unchanged: true }));
    await new Promise(resolve => setTimeout(resolve, wait));
  }
}
export async function settleImageNavigation(page) {
  // Full reloads must not abort lazy chunks/fonts from the preceding document.
  // WebSockets do not count toward Playwright's finite HTTP network-idle check.
  await page.waitForLoadState('networkidle', { timeout: 15000 });
}

async function regression() {
  assert.equal(process.platform, 'linux');
  assert.equal(process.env.GITHUB_ACTIONS, 'true');
  assert.equal(process.env.RUNNER_ENVIRONMENT, 'github-hosted');
  const require = createRequire(path.join(process.env.JRC_CC_PRODUCT_WORKSPACE, 'tests/playwright/package.json'));
  const { chromium } = require('@playwright/test');
  const { test } = await import('node:test');
  const browser = await chromium.launch({ channel: 'chrome', headless: true });
  const gates = new Map();
  const server = createServer((req, res) => {
    const url = new URL(req.url, 'http://127.0.0.1');
    const mode = url.searchParams.get('case');
    if (url.pathname === '/start') {
      res.setHeader('Content-Type', 'text/html');
      res.end('<body>Fixture<script>addEventListener("load",()=>{for(const ext of ["js","css","woff2"])fetch("/slow."+ext+"?case='+mode+'");});</script>');
    } else if (url.pathname.startsWith('/slow.')) {
      const gate = gates.get(mode);
      gate.pending.push(res);
      if (gate.pending.length === 3) gate.ready();
    } else if (url.pathname === '/missing.css') {
      res.writeHead(404, { 'Content-Type': 'text/css' });
      res.end('missing');
    } else {
      res.end('Finished');
    }
  });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  const base = 'http://127.0.0.1:' + server.address().port;
  async function prepare(name) {
    const page = await browser.newPage();
    const failures = [];
    observeImageAssets(page, failures);
    let ready;
    const started = new Promise(resolve => { ready = resolve; });
    const gate = { pending: [], ready };
    gates.set(name, gate);
    await page.goto(base + '/start?case=' + name);
    await started;
    return { page, failures, gate };
  }
  try {
    await test('reproduces all three real in-flight asset aborts before an immediate full navigation', async () => {
      const { page, failures, gate } = await prepare('baseline');
      await page.goto(base + '/end');
      await settleImageNavigation(page);
      assert.equal(failures.length, 3);
      assert.ok(failures.every(row => row.kind === 'requestfailed' && /ABORTED|CANCELLED/i.test(row.error)));
      for (const response of gate.pending) response.end('done');
      await page.close();
    });
    await test('waits for all pending assets before navigating and retains a strict empty failure list', async () => {
      const { page, failures, gate } = await prepare('corrected');
      let settled = false;
      const idle = settleImageNavigation(page).then(() => { settled = true; });
      // Actual outstanding HTTP responses, not a mocked readiness result.
      assert.equal(settled, false);
      for (const response of gate.pending) response.end('done');
      await idle;
      assert.equal(settled, true);
      await page.goto(base + '/end');
      await settleImageNavigation(page);
      assert.deepEqual(failures, []);
      await page.close();
    });
    await test('does not hide genuine missing assets after synchronization', async () => {
      const page = await browser.newPage();
      const failures = [];
      observeImageAssets(page, failures);
      await page.goto(base + '/end');
      await page.evaluate(url => fetch(url), base + '/missing.css');
      await settleImageNavigation(page);
      assert.deepEqual(failures, [{ path: '/missing.css', kind: 'http', status: 404 }]);
      await page.close();
    });
    await test('distinguishes the unique global menu from an existing native operation menu without hiding denied links', { timeout: 20000 }, async () => {
      const page = await browser.newPage();
      await page.setContent('<aside><a id="global" href="/app/accounts/2/contact-center/operacao">Call Center</a></aside><aside data-contact-center-navigation><a data-contact-center-destination="jrc_contact_center_operation" href="/app/accounts/2/contact-center/operacao">Operacao</a></aside>');
      const allLinks = page.locator('aside a[href="/app/accounts/2/contact-center/operacao"]');
      assert.equal(await allLinks.count(), 2);
      const global = globalCallCenterLink(page, 2);
      assert.equal(await global.count(), 1);
      assert.equal(await global.getAttribute('id'), 'global');
      await page.locator('#global').evaluate(element => element.remove());
      assert.equal(await global.count(), 0);
      // A denied probe must still inspect ALL links, including the contextual menu.
      assert.equal(await allLinks.count(), 1);
      await page.locator('[data-contact-center-navigation]').evaluate(element => element.remove());
      assert.equal(await allLinks.count(), 0);
      await page.close();
    });
    await test('closes an open mobile drawer through its native toggle and leaves an already closed drawer closed', { timeout: 20000 }, async () => {
      const page = await browser.newPage({ viewport: { width: 390, height: 844 } });
      await page.setContent('<aside id="drawer" style="position:fixed;inset:0 auto 0 0;width:292px;background:white;z-index:40">Menu</aside><div id="mobile-sidebar-launcher" class="ltr:translate-x-48" style="position:fixed;left:208px;bottom:16px;z-index:40"><button>Toggle</button></div><button id="destination" style="position:fixed;left:20px;top:120px" onclick="this.dataset.clicked=\'true\'">Navigation</button>');
      await page.locator('#mobile-sidebar-launcher button').evaluate(button => {
        button.addEventListener('click', () => {
          const launcher = document.getElementById('mobile-sidebar-launcher');
          launcher.classList.toggle('ltr:translate-x-48');
          document.getElementById('drawer').style.transform =
            launcher.classList.contains('ltr:translate-x-48') ? '' : 'translateX(-100%)';
        });
      });
      await assert.rejects(page.locator('#destination').click({ timeout: 700 }), /Timeout/);
      await closeGlobalMobileSidebar(page);
      await page.locator('#destination').click();
      assert.equal(await page.locator('#destination').getAttribute('data-clicked'), 'true');
      await closeGlobalMobileSidebar(page);
      assert.equal(await page.locator('#mobile-sidebar-launcher').getAttribute('class'), '');
      await page.close();
    });
    await test('paces the sixth login inside the existing5 per300seconds without discarding attempts or changing the limit', { timeout: 20000 }, () => {
      const attempts = [0, 60000, 120000, 180000, 240000];
      const original = [...attempts];
      assert.equal(nativeLoginDelay(attempts.slice(0, 4), 250000), 0);
      assert.equal(nativeLoginDelay(attempts, 250000), 51000);
      assert.equal(nativeLoginDelay(attempts, 301000), 0);
      assert.deepEqual(attempts, original);
      attempts.push(301000);
      assert.equal(nativeLoginDelay(attempts, 301001), 59999);
      assert.throws(() => nativeLoginDelay([100, 1], 200));
      assert.throws(() => nativeLoginDelay([201], 200));
    });
  } finally {
    await browser.close();
    server.closeAllConnections();
    await new Promise(resolve => server.close(resolve));
  }
}
if (process.argv[1] && pathToFileURL(path.resolve(process.argv[1])).href === import.meta.url)
  await regression();
