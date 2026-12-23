// Full built application only: no fixture entry, injected store, grants or auth headers.
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import fs from 'node:fs';
import { createRequire } from 'node:module';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { paceNativeLogin, closeGlobalMobileSidebar, globalCallCenterLink, observeImageAssets, settleImageNavigation } from './image_navigation.mjs';

assert.equal(process.platform, 'linux');
assert.equal(process.env.GITHUB_ACTIONS, 'true');
assert.equal(process.env.RUNNER_ENVIRONMENT, 'github-hosted');
assert.equal(process.env.JRC_CC_IMAGE_UI, '1');
const root = path.resolve(process.env.JRC_CC_PRODUCT_WORKSPACE);
assert.match(process.env.EXPECTED_INFRA_SHA, /^[0-9a-f]{40}$/);
assert.equal(process.env.GITHUB_SHA, process.env.EXPECTED_INFRA_SHA);
const require = createRequire(path.join(root, 'tests/playwright/package.json'));
const { chromium, expect } = require('@playwright/test');
const { measureLocatorTextContrast } = await import(
  pathToFileURL(
    path.join(
      root,
      'tests/playwright/tests/e2e/ui/call-center-text-contrast.mjs'
    )
  )
);
const session = JSON.parse(
  fs.readFileSync(process.env.JRC_CC_IMAGE_UI_SESSION, 'utf8')
);
assert.equal(session.source_sha, '19d51eedbde4fc5d5252de0745ce520c89ca6a69');
assert.equal(session.source_sha, process.env.SOURCE_SHA);
assert.equal(session.explicit_synthetic_grants_only, true);
assert.equal(session.external_provider_connected, false);
assert.deepEqual(Object.keys(session.targets).sort(), [
  'desktop-dark',
  'desktop-light',
  'mobile-dark',
  'mobile-light',
]);
const base = new URL(process.env.JRC_CC_IMAGE_UI_BASE);
assert.match(base.hostname, /^172\.(1[6-9]|2[0-9]|3[01])\.\d+\.\d+$/);
assert.equal(base.protocol, 'http:');
assert.equal(base.port, '3000');
const output = path.resolve(process.env.JRC_CC_IMAGE_UI_OUTPUT);
assert.ok(output.startsWith(path.resolve(process.env.RUNNER_TEMP) + path.sep));
fs.mkdirSync(output); // A previous probe must never be overwritten or silently replayed.
const passwords = Object.values(session.targets).flatMap(target =>
  Object.values(target).map(user => user.password)
);
passwords.push(...Object.values(session.catalog).map(user => user.password));
const sanitize = value =>
  passwords.reduce(
    (text, password) => text.replaceAll(password, '[REDACTED]'),
    String(value)
  );
const receipt = {
  source_sha: session.source_sha,
  account_id: String(session.account_id),
  built_image_id: process.env.JRC_CC_IMAGE_ID,
  real_built_application: true,
  fixture_entry_used: false,
  native_login: true,
  synthetic_database_only: true,
  external_integration_homologation: false,
  cases: [],
  passed: false,
};
assert.match(receipt.built_image_id, /^sha256:[0-9a-f]{64}$/);
// The source is immutable; fail rather than guessing a changed security policy.
assert.match(fs.readFileSync(path.join(root, 'config/initializers/rack_attack.rb'), 'utf8'),
  /throttle\('login\/ip', limit: 5, period: 5\.minutes\)/);
const nativeLoginAttempts = [];
const browser = await chromium.launch({ channel: 'chrome', headless: true });
try {
  for (const [mode, actors] of Object.entries(session.targets)) {
    const mobile = mode.startsWith('mobile');
    const dark = mode.endsWith('dark');
    assert.deepEqual(Object.keys(actors).sort(), ['denied', 'operator']);
    for (const [kind, actor] of Object.entries(actors)) {
      const context = await browser.newContext({
        viewport: { width: mobile ? 390 : 1440, height: mobile ? 844 : 1000 },
        isMobile: mobile,
        hasTouch: mobile,
        locale: 'pt-BR',
        colorScheme: dark ? 'dark' : 'light',
        timezoneId: 'America/Sao_Paulo',
      });
      const errors = [];
      const failedAssets = [];
      const serverErrors = [];
      const blockedExternal = [];
      const nativeSubscriptions = [];
      await context.route('**/*', async route => {
        const url = new URL(route.request().url());
        if (
          ['data:', 'blob:'].includes(url.protocol) ||
          url.origin === base.origin
        )
          await route.continue();
        else {
          blockedExternal.push(url.origin + url.pathname);
          await route.abort('blockedbyclient');
        }
      });
      // Do not intercept the real local ActionCable connection. Only deny other origins.
      const ownSocketPattern = `ws://${base.host.replaceAll('.', '[.]')}(?:/|$)`;
      await context.routeWebSocket(
        new RegExp(`^(?!${ownSocketPattern})`),
        socket => {
          const url = new URL(socket.url());
          blockedExternal.push(url.origin + url.pathname);
          return socket.close();
        }
      );
      const page = await context.newPage();
      let unitProof;
      page.on('websocket', socket => {
        const url = new URL(socket.url());
        if (url.protocol !== 'ws:' || url.host !== base.host) return;
        socket.on('framereceived', ({ payload }) => {
          try {
            const message = JSON.parse(String(payload));
            if (message.type !== 'confirm_subscription') return;
            const selected = JSON.parse(message.identifier);
            if (selected.channel !== 'RoomChannel') return;
            // Never retain the raw identifier or its pubsub token.
            nativeSubscriptions.push({
              channel: selected.channel,
              account_id: String(selected.account_id),
              user_id: String(selected.user_id),
            });
          } catch {
            /* Protocol frames that are not confirmations cannot satisfy this proof. */
          }
        });
      });
      let nativeHeaders;
      page.on('request', request => {
        const url = new URL(request.url());
        if (url.origin === base.origin && url.pathname === '/auth/sign_in' && request.method() === 'POST')
          nativeLoginAttempts.push(performance.now());
        if (url.origin !== base.origin || !url.pathname.startsWith('/api/v1/'))
          return;
        const headers = request.headers();
        if (
          headers.uid === actor.email &&
          headers.client &&
          headers['access-token']
        ) {
          nativeHeaders = Object.fromEntries(
            ['uid', 'client', 'access-token', 'token-type', 'expiry']
              .filter(key => headers[key])
              .map(key => [key, headers[key]])
          );
        }
      });
      page.on('pageerror', error => errors.push(sanitize(error.message)));
      page.on('response', response => {
        const url = new URL(response.url());
        if (response.status() >= 500)
          serverErrors.push({ path: url.pathname, status: response.status() });
      });
      observeImageAssets(page, failedAssets);
      try {
        await page.goto(new URL('/app/login', base).href);
        await page.locator('input[name=email_address]').fill(actor.email);
        await page.locator('input[name=password]').fill(actor.password);
        await paceNativeLogin(nativeLoginAttempts);
        const [loginResponse] = await Promise.all([
          page.waitForResponse(response => {
            const url = new URL(response.url());
            return url.origin === base.origin && url.pathname === '/auth/sign_in' && response.request().method() === 'POST';
          }, { timeout: 45000 }),
          page.getByTestId('submit_button').click(),
        ]);
        receipt.last_native_login_status = loginResponse.status();
        assert.equal(loginResponse.status(), 200, 'Native login must succeed without throttling or retries');
        await page.waitForURL(
          url => url.pathname.startsWith(`/app/accounts/${session.account_id}/`),
          { timeout: 45000 }
        );
        if (mobile)
          await page.locator('#mobile-sidebar-launcher button').click();
        const allCallCenterLinks = page.locator(
          `aside a[href="/app/accounts/${session.account_id}/contact-center/operacao"]`
        );
        const globalCallCenter = globalCallCenterLink(page, session.account_id);
        if (kind === 'operator') {
          await expect(globalCallCenter).toHaveCount(1);
          await expect(globalCallCenter).toBeVisible();
          await globalCallCenter.click();
          await expect(
            page.locator('[data-native-contact-center-layout]')
          ).toBeVisible();
          const control = page.locator(
            '[data-contact-center-destination=jrc_contact_center_control_desk]'
          );
          if (mobile) {
            await closeGlobalMobileSidebar(page);
            await page
              .locator(
                '[data-native-contact-center-layout] > header button[aria-expanded]'
              )
              .click();
          }
          await control.click();
          await expect(page.locator('[data-control-desk]')).toBeVisible();
          await expect(page.locator('[data-card]')).toHaveCount(15);
          await settleImageNavigation(page);
          await page.reload();
          await expect(page.locator('[data-card]')).toHaveCount(15);
          await expect(page.locator('body')).toHaveClass(
            dark ? /(?:^|\s)dark(?:\s|$)/ : /^(?!.*(?:^|\s)dark(?:\s|$)).*$/
          );
          assert.equal(
            await page.evaluate(
              () => document.documentElement.scrollWidth <= innerWidth
            ),
            true
          );
          await expect(page.locator('[data-card]').first().locator('..')).toHaveCSS('display','grid');
          const frame = 'desk-' + mode + '.png';
          const snapshot = await page.screenshot({ path:path.join(output,frame), animations:'disabled', caret:'hide' });
          receipt.desk_screens ??= {};
          receipt.desk_screens[frame] = createHash('sha256').update(snapshot).digest('hex');
          const contrast = await measureLocatorTextContrast(
            page.locator('[data-card=numbers] h2')
          );
          assert.ok(contrast.ratio >= 4.5);
          if (mode === 'desktop-light') {
            const home = new URL(page.url());
            const keys = await page.locator('a[data-card]').evaluateAll(nodes => nodes.map(n => n.dataset.card));
            assert.equal(new Set(keys).size, 15);
            receipt.section_screens = {};
            for (const key of [...keys, 'audit']) {
              assert.match(key, /^[a-z]+$/);
              const trigger = key === 'audit'
                ? page.locator('[data-control-desk] a[href*="/control-desk/audit"]').first()
                : page.locator('a[data-card="' + key + '"]');
              const next = new URL(await trigger.getAttribute('href'), home);
              assert.equal(next.origin, home.origin);
              assert.equal(next.pathname, home.pathname + '/' + key);
              await trigger.click();
              const section = page.locator(key === 'audit' ? '[data-configuration-audit-page]' :
                key === 'distribution' ? '[data-routing-workspace]' : '[data-administration-section]');
              await expect(section).toBeVisible({ timeout:15000 });
              assert.equal(new URL(page.url()).pathname, next.pathname);
              await expect(page.locator('[data-section-overview]')).toHaveCount(0);
              await expect(page.locator('[data-control-desk] > [role=alert]')).toHaveCount(0);
              await settleImageNavigation(page);
              await section.scrollIntoViewIfNeeded();
              assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth));
              if (key === 'recordings' || key === 'pabx') {
                const link = section.locator(key === 'recordings' ? '[data-native-recordings-entry]' : '[data-native-pabx-observations-link]');
                await expect(link).toBeVisible();
                const target = new URL(await link.getAttribute('href'), home);
                assert.equal(target.origin, home.origin);
                assert.ok(target.pathname.startsWith('/app/accounts/' + session.account_id + '/'));
                assert.equal(target.searchParams.get('from_control_desk'), '1');
              }
              if (key === 'approvals') {
                const link = section.locator('[data-native-contact-center-approvals]');
                receipt.native_approval_entry = await link.count();
                if (receipt.native_approval_entry) {
                  const target = new URL(await link.getAttribute('href'), home);
                  assert.equal(target.origin, home.origin);
                  assert.ok(target.pathname.startsWith('/app/accounts/' + session.account_id + '/'));
                  assert.equal(target.searchParams.get('module_key'), 'contact_center');
                }
              }
              const filename = 'section-' + key + '.png';
              const frame = await page.screenshot({path:path.join(output, filename), animations:'disabled', caret:'hide'});
              receipt.section_screens[filename] = createHash('sha256').update(frame).digest('hex');
              // The audit tab adds URL filters. Verify the account and path independently of the query.
              const back = page.locator('[data-control-desk] > header a').first();
              const targetHome = new URL(await back.getAttribute('href'), home);
              assert.equal(targetHome.origin, home.origin);
              assert.equal(targetHome.pathname, home.pathname);
              await back.click();
              await expect(page.locator('a[data-card]')).toHaveCount(15);
              assert.equal(new URL(page.url()).pathname, home.pathname);
              await settleImageNavigation(page);
            }
          }

          await page.locator('[data-card=general]').click();
          const section = page.locator('[data-administration-section]');
          await section.locator('[data-create]').click();
          const dialog = page.getByRole('dialog');
          await expect(dialog).toBeVisible();
          const name = `SYNTHETIC full image ${mode}`;
          const code = `IMAGE_${mode.replaceAll('-', '_')}`;
          await dialog.getByLabel('Nome', { exact: true }).fill(name);
          await dialog.getByLabel('Código', { exact: true }).fill(code);
          const unitPath = `/api/v1/accounts/${session.account_id}/jrc_contact_center/units`;
          const createdResponse = page.waitForResponse(
            response =>
              new URL(response.url()).pathname === unitPath &&
              response.request().method() === 'POST'
          );
          await dialog
            .getByRole('button', { name: 'Salvar', exact: true })
            .click();
          const created = await createdResponse;
          assert.equal(created.status(), 201);
          const createdUnit = (await created.json()).item;
          assert.match(String(createdUnit.id), /^[1-9][0-9]*$/);
          assert.equal(createdUnit.name, name);
          await expect(dialog).not.toBeVisible();
          await section.getByLabel('Pesquisar', { exact: true }).fill(name);
          await section
            .getByRole('button', { name: 'Aplicar filtros', exact: true })
            .click();
          const row = section.locator(`[data-resource-id="${createdUnit.id}"]`);
          await expect(row).toContainText(name);
          await row.locator('[data-edit]').click();
          await dialog
            .getByLabel('Nome', { exact: true })
            .fill(`${name} revised`);
          assert.equal(
            await dialog.evaluate(
              element => element.scrollWidth <= element.clientWidth
            ),
            true
          );
          const updatedResponse = page.waitForResponse(
            response =>
              new URL(response.url()).pathname ===
                unitPath + '/' + createdUnit.id &&
              response.request().method() === 'PATCH'
          );
          await dialog
            .getByRole('button', { name: 'Salvar', exact: true })
            .click();
          const updated = await updatedResponse;
          assert.equal(updated.status(), 200);
          assert.equal((await updated.json()).item.name, `${name} revised`);
          await expect(dialog).not.toBeVisible();
          await settleImageNavigation(page);
          await page.reload();
          await expect(
            section.locator(`[data-resource-id="${createdUnit.id}"]`)
          ).toContainText(`${name} revised`);
          unitProof = {
            id: String(createdUnit.id),
            name: `${name} revised`,
            created_status: 201,
            updated_status: 200,
            persisted_after_reload: true,
            actual_native_dialog: true,
          };
          receipt.cases.push({
            mode,
            kind,
            native_login_and_menu: true,
            native_cards: 15,
            reload_preserved: true,
            actual_dark_theme: dark,
            contrast,
            errors,
            serverErrors,
            failedAssets,
            blockedExternal,
          });
        } else {
          await expect(allCallCenterLinks).toHaveCount(0);
          await settleImageNavigation(page);
          await page.goto(
            new URL(
              `/app/accounts/${session.account_id}/contact-center/control-desk`,
              base
            ).href
          );
          await expect(page.locator('[data-control-desk]')).toHaveCount(0);
          await expect(page.locator('[data-native-contact-center-layout]')).toHaveCount(0);
          await expect(allCallCenterLinks).toHaveCount(0);
          assert.ok(
            new URL(page.url()).pathname.startsWith(
              `/app/accounts/${session.account_id}/`
            )
          );
          receipt.cases.push({
            mode,
            kind,
            native_menu_hidden: true,
            direct_route_not_rendered: true,
            errors,
            serverErrors,
            failedAssets,
            blockedExternal,
          });
        }
        // Copy only headers observed on actual requests made after the native UI login.
        // Never infer API denial from an anonymous request or inject a fixture token.
        assert.ok(nativeHeaders?.uid === actor.email);
        const profile = await page.request.get(
          new URL('/api/v1/profile', base).href,
          { headers: nativeHeaders, maxRedirects: 0 }
        );
        assert.equal(profile.status(), 200);
        const identified = await profile.json();
        assert.equal(String(identified.id), String(actor.user_id));
        const fresh = profile.headers();
        const currentHeaders = { ...nativeHeaders };
        for (const key of Object.keys(nativeHeaders))
          if (fresh[key]) currentHeaders[key] = fresh[key];
        const authorized = await page.request.get(
          new URL(
            `/api/v1/accounts/${session.account_id}/jrc_contact_center/context`,
            base
          ).href,
          { headers: currentHeaders, maxRedirects: 0 }
        );
        assert.equal(authorized.status(), kind === 'operator' ? 200 : 401);
        if (kind === 'operator') {
          const readback = await page.request.get(
            new URL(
              `/api/v1/accounts/${session.account_id}/jrc_contact_center/units/${unitProof.id}`,
              base
            ).href,
            { headers: currentHeaders, maxRedirects: 0 }
          );
          assert.equal(readback.status(), 200);
          const data = await readback.json();
          assert.equal(String(data.account_id), String(session.account_id));
          assert.equal(String(data.item.id), unitProof.id);
          assert.equal(data.item.name, unitProof.name);
          unitProof.authenticated_readback_status = 200;
          receipt.cases.at(-1).unit_editor = unitProof;
        }
        receipt.cases.at(-1).native_login_status = loginResponse.status();
        receipt.cases.at(-1).authenticated_native_user_id = identified.id;
        receipt.cases.at(-1).authenticated_context_status = authorized.status();
        await expect
          .poll(
            () =>
              nativeSubscriptions.some(
                row =>
                  row.account_id === String(session.account_id) &&
                  row.user_id === String(actor.user_id)
              ),
            { timeout: 15000 }
          )
          .toBe(true);
        receipt.cases.at(-1).native_room_subscription =
          nativeSubscriptions.find(
            row =>
              row.account_id === String(session.account_id) &&
              row.user_id === String(actor.user_id)
          );
        await settleImageNavigation(page);
        assert.deepEqual(errors, []);
        assert.deepEqual(failedAssets, []);
        assert.deepEqual(serverErrors, []);
        const screenshot = path.join(output, `${mode}-${kind}.png`);
        await page.screenshot({ path: screenshot, fullPage: true });
        receipt.cases.at(-1).screenshot = {
          basename: path.basename(screenshot),
          sha256: createHash('sha256')
            .update(fs.readFileSync(screenshot))
            .digest('hex'),
        };
      } catch (error) {
        const screenshot = path.join(output, `${mode}-${kind}-failure.png`);
        await page
          .screenshot({ path: screenshot, fullPage: false, animations: 'disabled', caret: 'hide', timeout: 5000 })
          .catch(() => null);
        // Failure evidence cannot authorize a case or expose credentials/storage.
        // Keep URL paths only; never serialize headers, cookies, HTML or input values.
        let visibleStructure;
        try {
          visibleStructure = await Promise.race([
            page.evaluate(() => ({
              ready_state: document.readyState,
              body_classes: document.body?.className || '',
              aside_count: document.querySelectorAll('aside').length,
              native_layout_count: document.querySelectorAll(
                '[data-native-contact-center-layout]'
              ).length,
              control_desk_count: document.querySelectorAll(
                '[data-control-desk]'
              ).length,
              sidebar_link_paths: Array.from(
                document.querySelectorAll('aside a[href]')
              ).slice(0, 60).map(link => new URL(link.href).pathname),
            })),
            new Promise(resolve => setTimeout(() => resolve({
              unavailable: 'diagnostic evaluation timed out',
            }), 2000)),
          ]);
        } catch {
          visibleStructure = { unavailable: 'diagnostic evaluation failed' };
        }
        receipt.failed_case = {
          mode,
          kind,
          diagnostic_only: true,
          current_path: new URL(page.url()).pathname,
          visible_structure: visibleStructure,
          page_errors: errors.slice(0, 30),
          failed_assets: failedAssets.slice(0, 30),
          server_errors: serverErrors.slice(0, 30),
          blocked_external_paths: blockedExternal.slice(0, 30),
          screenshot: fs.existsSync(screenshot)
            ? path.basename(screenshot)
            : null,
          screenshot_sha256: fs.existsSync(screenshot)
            ? createHash('sha256').update(fs.readFileSync(screenshot)).digest('hex')
            : null,
        };
        throw error;
      } finally {
        await context.close();
      }
    }
  }
  assert.equal(nativeLoginAttempts.length, 8);
  receipt.native_login_requests = nativeLoginAttempts.length;
  assert.equal(receipt.cases.length, 8);
  assert.equal(
    new Set(receipt.cases.map(row => row.mode + '|' + row.kind)).size,
    8
  );
  // Keep the eight existing cases intact. Exercise the account-specific view
  // with three extra native sessions on the same isolated application.
  receipt.catalog = [];
  const permitted = ['queues', 'ivr', 'hours', 'audio', 'pauses', 'closures', 'distribution', 'general'];
  const restricted = ['numbers', 'extensions', 'permissions', 'recordings', 'pabx', 'approvals', 'integrations'];
  for (const role of ['administrator', 'agent', 'new_administrator']) {
    const actor = session.catalog[role];
    const admin = role !== 'agent';
    const fresh = role === 'new_administrator';
    const granted = fresh ? [] : permitted;
    const allKeys = [...permitted, ...restricted].sort();
    const visible = admin ? allKeys : [...permitted].sort();
    const opened = [];
    const context = await browser.newContext({ viewport: { width: 1920, height: 1250 }, locale: 'pt-BR' });
    try {
      await context.route('**/*', route => {
        const url = new URL(route.request().url());
        return url.origin === base.origin || ['data:', 'blob:'].includes(url.protocol)
          ? route.continue() : route.abort('blockedbyclient');
      });
      await context.routeWebSocket(new RegExp('^(?!ws://' + base.host.replaceAll('.', '[.]') + '(?:/|$))'), socket => socket.close());
      const page = await context.newPage();
      const errors = [];
      observeImageAssets(page, errors);
      page.on('pageerror', () => errors.push('page error'));
      page.on('request', request => {
        if (request.method() === 'POST' && new URL(request.url()).pathname === '/auth/sign_in')
          nativeLoginAttempts.push(performance.now());
      });
      page.on('response', response => {
        if (response.status() >= 500) errors.push(response.status());
      });
      await page.goto(new URL('/app/login', base).href);
      await page.locator('input[name=email_address]').fill(actor.email);
      await page.locator('input[name=password]').fill(actor.password);
      await paceNativeLogin(nativeLoginAttempts);
      const [login] = await Promise.all([
        page.waitForResponse(r => new URL(r.url()).pathname === '/auth/sign_in' && r.request().method() === 'POST'),
        page.getByTestId('submit_button').click(),
      ]);
      assert.equal(login.status(), 200);
      await page.waitForURL(url => url.pathname.startsWith('/app/accounts/1/'), { timeout: 45000 });
      await settleImageNavigation(page);
      const apiPath = '/api/v1/accounts/1/jrc_contact_center/administration';
      const desk = new URL('/app/accounts/1/contact-center/control-desk', base).href;
      const deskEntry = page.locator('aside a[href="/app/accounts/1/contact-center/control-desk"]:not([data-contact-center-destination])');
      if (fresh) await expect(deskEntry).toHaveCount(1);
      const [metadata] = await Promise.all([
        page.waitForResponse(r => new URL(r.url()).pathname === apiPath && r.request().method() === 'GET'),
        fresh ? deskEntry.click() : page.goto(desk),
      ]);
      assert.equal(metadata.status(), 200);
      const data = await metadata.json();
      assert.equal(String(data.account_id), '1');
      assert.deepEqual(data.cards.map(c => c.key).sort(), visible);
      assert.deepEqual(data.cards.filter(c => !c.desk_read).map(c => c.key), granted);
      if (admin) {
        assert.equal(data.native_links.access_editor, false);
        assert.equal(data.native_links.access_reader, 'account');
      }
      if (admin) assert.deepEqual([...data.desk_sections].sort(), allKeys);
      else assert.equal(data.desk_sections, undefined);
      if (fresh) {
        assert.equal(data.desk_only, true);
        assert.deepEqual(data.capabilities, {});
        assert.deepEqual(Object.keys(data).sort(), ['account_id','capabilities','cards','contract_version','desk_only','desk_sections','native_links']);
      } else {
        for (const p of ['administer','audit','approve','recordings_view']) assert.equal(data.capabilities[p], false);
      }
      const verifyGrid = async () => {
        await expect(page.locator('[data-card]')).toHaveCount(admin ? 15 : 8);
        await expect(page.locator('a[data-card]')).toHaveCount(admin ? 15 : 8);
        assert.deepEqual(await page.locator('a[data-card]').evaluateAll(nodes => nodes.map(x => x.dataset.card).sort()), admin ? allKeys : [...permitted].sort());
        await expect(page.locator('[data-card-restricted]')).toHaveCount(0);
        const locked = page.locator('article[data-card][aria-disabled=true]');
        assert.deepEqual(await locked.evaluateAll(nodes => nodes.map(x => x.dataset.card)), []);
        await expect(locked.locator('a,button,[data-card-state],[data-card-count-label]')).toHaveCount(0);
        assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth));
      };
      await verifyGrid();
      await settleImageNavigation(page);
      await page.reload();
      await verifyGrid();
      await settleImageNavigation(page);
      const shot = path.join(output, 'catalog-' + role + '.png');
      await page.locator('[data-control-desk]').screenshot({ path: shot, animations:'disabled' });
      const headers = metadata.request().headers();
      assert.equal(headers.uid, actor.email);
      const own = Object.fromEntries(['uid','client','access-token','token-type','expiry'].filter(k => headers[k]).map(k => [k,headers[k]]));
      const profile = await page.request.get(new URL('/api/v1/profile', base).href, { headers:own, maxRedirects:0 });
      assert.equal(profile.status(), 200);
      const member = await profile.json();
      assert.equal(String(member.id), String(actor.user_id));
      assert.equal(member.accounts.find(a => String(a.id) === '1').role, admin ? 'administrator' : 'agent');
      if (fresh) {
        const permissions = member.accounts.find(a => String(a.id) === '1').permissions;
        assert.ok(permissions.includes('jrc_control_desk_navigation'));
        assert.deepEqual(permissions.filter(p => p.startsWith('jrc_contact_center_')), []);
      }
      for (const k of Object.keys(own)) if (profile.headers()[k]) own[k] = profile.headers()[k];
      const refused = await page.request.get(new URL('/api/v1/accounts/1/jrc_contact_center/recordings',base).href,{headers:own,maxRedirects:0});
      assert.ok([401,403].includes(refused.status()), 'Protected recordings must be denied');
      for (const k of Object.keys(own)) if (refused.headers()[k]) own[k] = refused.headers()[k];
      const stillAuthorized = await page.request.get(new URL(apiPath,base).href,{headers:own,maxRedirects:0});
      assert.equal(stillAuthorized.status(),200);
      assert.deepEqual((await stillAuthorized.json()).cards.map(c=>c.key).sort(),visible);
      if (admin) {
        const calls = [];
        page.on('request', req => {
          if (new URL(req.url()).pathname.startsWith(apiPath + '/')) calls.push(req.method());
        });
        for (const key of fresh ? allKeys : restricted) {
          await settleImageNavigation(page);
          await page.locator('a[data-card="' + key + '"]').click();
          await expect(page.locator('[data-administration-section] h2')).toBeVisible();
          await expect(page.locator('[data-control-desk] [role=alert], [data-section-overview], [data-administration-section] [data-create], [data-native-recordings-entry], [data-publish-open]')).toHaveCount(0);
          await settleImageNavigation(page);
          await page.locator('[data-control-desk] a[href$="/control-desk"]').first().click();
          await verifyGrid();
          opened.push(key);
        }
        assert.ok(calls.length >= 1 && calls.every(method => method === 'GET'));
      }
      await settleImageNavigation(page);
      if (role === 'administrator') {
        await page.locator('a[data-card=ivr]').click();
        await page.locator('[data-native-ivr-drafts]').click();
        const row = page.locator('[data-ivr-draft]').filter({ hasText: 'SYNTHETIC BRD Review' });
        await expect(row).toBeVisible({timeout:20000});
        const draftId = await row.getAttribute('data-ivr-draft');
        assert.match(draftId, /^[1-9][0-9]*$/);
        await row.locator('button').click();
        const editor = page.locator('[data-ivr-editor]');
        await editor.getByRole('tab',{name:/bRd/i}).click();
        const pathName = '/api/v1/accounts/1/jrc_contact_center/ivr_drafts/' + draftId + '/brd_plan';
        const checked = async caption => {
          const waiting=page.waitForResponse(r=>new URL(r.url()).origin === base.origin && new URL(r.url()).pathname === pathName && r.request().method() === 'POST',{timeout:20000});
          await editor.getByRole('button',{name:caption,exact:true}).click();
          const r=await waiting;
          assert.equal(r.status(),200);
          assert.ok((r.headers()['cache-control']||'').includes('no-store'));
          const data=await r.json();
          assert.equal(data.revision,1);
          assert.equal(data.plan.publishable,false);
          assert.equal(data.plan.provider_applied,false);
          assert.equal(data.plan.start,'sales');
          assert.equal(data.inventory.status,'disabled');
          return data;
        };
        await checked('Verificar fluxo');
        const digits=editor.locator('input[maxlength="128"]:visible');
        await digits.fill('1');
        const {rehearsal}=await checked('Conferir destino no bRd');
        assert.equal(rehearsal.outcome,'queue_destination');
        assert.equal(rehearsal.dispatch,'inventory_required');
        assert.equal(rehearsal.local_only,true);
        assert.equal(rehearsal.provider_applied,false);
        assert.equal(rehearsal.trace[0].node_id,'sales');
        await expect(editor.locator('article').filter({hasText:'sales'}).first()).toBeVisible();
        await settleImageNavigation(page);
        const shot = await page.screenshot({path:path.join(output,'flow-brd.png'),animations:'disabled',caret:'hide'});
        receipt.brd={role,local_only:rehearsal.local_only,provider_applied:rehearsal.provider_applied,dispatch:rehearsal.dispatch,outcome:rehearsal.outcome,sha256:createHash('sha256').update(shot).digest('hex')};
      }
      await page.goto(desk + '/recordings');
      if (admin) {
        await expect(page.locator('[data-administration-section] h2')).toBeVisible();
        await expect(page.locator('[data-section-overview], [data-native-recordings-entry], [data-administration-section] audio')).toHaveCount(0);
      } else {
        await expect(page.locator('[data-control-desk] [role=alert]')).toContainText('Seção indisponível');
        await expect(page.locator('[data-administration-section]')).toHaveCount(0);
      }
      await settleImageNavigation(page);
      if (fresh) {
        await page.goto(desk + '/permissions?permission_scope=users');
        const search = page.locator('[data-authority-filters] input');
        await search.fill('SYNTHETIC catalog agent');
        await search.press('Enter');
        const agent = page.locator('[data-authority-row]').filter({ hasText: 'SYNTHETIC catalog agent' });
        await agent.locator('[data-edit-authority]').click();
        const matrix = page.locator('[data-agent-module-matrix]');
        await expect(matrix).toBeVisible();
        await expect(matrix.locator('[data-module-operation$=".view"]')).toHaveCount(19);
        await expect(matrix.locator('[data-module-operation]:enabled')).toHaveCount(0);
        await expect(matrix.locator('[data-matrix-tab]')).toHaveCount(4);
        await matrix.screenshot({path:path.join(output, 'figure11.png'), animations:'disabled'});
        receipt.module_view = { account: 1, modules: 19, categories: 4, readonly: true };
      }
      assert.deepEqual(errors, []);
      receipt.catalog.push({ role, user: member.id, account: 1, authorized: granted.length, cards: admin ? 15 : 8,
        restricted: 0, opened, authenticated_denial: refused.status(), protected_data_denied: true, direct_section_denied: !admin,
        screenshot_sha256:createHash('sha256').update(fs.readFileSync(shot)).digest('hex') });
    } finally {
      await context.close();
    }
  }
  assert.equal(nativeLoginAttempts.length, 11);
  assert.equal(receipt.catalog.length, 3);
  receipt.passed = true;
} catch (error) {
  receipt.failure = sanitize(error.message);
  throw new Error(receipt.failure);
} finally {
  await browser.close();
  fs.writeFileSync(
    path.join(output, 'receipt.json'),
    JSON.stringify(receipt, null, 2) + '\n',
    { flag: 'wx' }
  );
}
