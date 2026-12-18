import { openNativeRecordingList } from './call-center-native-recording-navigation.mjs';
import { expect } from '@playwright/test';
import fs from 'node:fs';
import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import {
  observeNativeChild,
  preserveNativeChildFailure,
} from './call-center-native-child-failure.mjs';
import { measureLocatorTextContrast } from './call-center-text-contrast.mjs';

// Extends the existing recording case after its original audit assertions. HTTP,
// SQL, CSS, ZIP and download are native; only the existing owned audio seam is synthetic.
export async function verifyNativeRecordingArchive(parent, info, target) {
  const page = await parent.context().newPage();
  observeNativeChild(page);
  const account = String(target.account_id);
  const base = `/api/v1/accounts/${account}/jrc_contact_center`;
  const archivePath = `${base}/recording_archives`;
  const errors = [];
  const prohibited = [];
  const posts = [];
  const dark = info.project.name.endsWith('dark');
  const screenshots = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.route('**/*', route => {
    const request = route.request();
    const url = new URL(request.url());
    const owned = ['http://127.0.0.1:5386', 'http://127.0.0.1:5387'].includes(
      url.origin
    );
    const download =
      owned && url.pathname === archivePath && request.method() === 'POST';
    if (download) posts.push(request.postDataJSON());
    if (
      ['http:', 'https:'].includes(url.protocol) &&
      (!owned || (!['GET', 'HEAD'].includes(request.method()) && !download))
    ) {
      prohibited.push(`${request.method()} ${url.origin}${url.pathname}`);
      return route.abort('blockedbyclient');
    }
    return route.continue();
  });
  await page.addInitScript(
    ({ auth, isDark }) => {
      Reflect.set(
        window,
        '__SYNTHETIC_AUTH__',
        JSON.parse(
          sessionStorage.getItem('synthetic-archive-profile') ||
            JSON.stringify(auth)
        )
      );
      document.addEventListener('DOMContentLoaded', () =>
        document.documentElement.classList.toggle('dark', isDark)
      );
    },
    { auth: target.operator, isDark: dark }
  );
  const open = async () => {
    await openNativeRecordingList(page, {
      url: `/app/accounts/${account}/contact-center/gravacoes?native_navigation=1`,
      accountId: account,
      total: 21,
      rows: 20,
    });
  };
  const capture = async suffix => {
    expect(
      await page.evaluate(
        () => document.documentElement.scrollWidth <= innerWidth
      )
    ).toBe(true);
    expect(
      await page
        .locator('html')
        .evaluate(node => node.classList.contains('dark'))
    ).toBe(dark);
    const file = `.codex/call-center-native-e2e/${info.project.name}-recording-archive-${suffix}.png`;
    await page.screenshot({ path: file });
    screenshots.push(file);
  };
  try {
    const listed = await page.request.get(
      `http://127.0.0.1:5387${base}/recordings`,
      { headers: target.operator }
    );
    expect(listed.status()).toBe(200);
    const data = await listed.json();
    expect(data.archive_limits).toEqual({
      max_entries: 20,
      max_bytes: 40 * 1024 ** 2,
    });
    const items = data.items
      .filter(row => String(row.id) !== target.timed_transcript_record.id)
      .slice(0, 2)
      .map(row => ({
        call_session_id: row.call_session_id,
        recording_id: String(row.id),
      }));
    expect(items).toHaveLength(2);
    await open();
    for (const item of items)
      await page
        .locator(`[data-recording-select="${item.recording_id}"]`)
        .check();
    await page.locator('[data-recording-archive-open]').click();
    const dialog = page.getByRole('dialog', {
      name: 'Revisar gravações selecionadas',
      exact: true,
    });
    await expect(dialog).toBeVisible();
    const downloadButton = dialog.getByRole('button', {
      name: 'Baixar ZIP revisado',
      exact: true,
    });
    await expect(downloadButton).toBeDisabled();
    expect(posts).toEqual([]);
    await page.locator('[data-recording-archive-reviewed]').check();
    await expect(downloadButton).toBeEnabled();
    const contrast = await measureLocatorTextContrast(
      dialog.locator('p').first()
    );
    expect(contrast.ratio).toBeGreaterThanOrEqual(4.5);
    await capture('review');
    const downloaded = page.waitForEvent('download');
    const completed = page.waitForResponse(
      response =>
        new URL(response.url()).pathname === archivePath &&
        response.request().method() === 'POST'
    );
    await downloadButton.click();
    const response = await completed;
    expect(response.status()).toBe(200);
    expect(response.headers()['cache-control']).toContain('no-store');
    const download = await downloaded;
    expect(download.suggestedFilename()).toBe('gravacoes-selecionadas.zip');
    const file = `.codex/call-center-native-e2e/${info.project.name}-recordings-selected.zip`;
    await download.saveAs(file);
    const sha256 = createHash('sha256')
      .update(fs.readFileSync(file))
      .digest('hex');
    expect(response.headers()['x-jrc-recording-archive-sha256']).toBe(sha256);
    expect(response.headers()['x-jrc-recording-archive-selection']).toBe(
      createHash('sha256').update(JSON.stringify(items)).digest('hex')
    );
    const inspected = JSON.parse(
      execFileSync(
        'python3',
        [
          '-B',
          '-c',
          `
import hashlib,json,sys,zipfile
with zipfile.ZipFile(sys.argv[1]) as z:
    assert z.testzip() is None
    m=json.loads(z.read('manifesto.json'))
    assert m['schema']=='jrc-private-recording-archive-v1' and m['account_id']==sys.argv[2]
    expected=json.loads(sys.argv[3])
    assert [{k:r[k] for k in ('call_session_id','recording_id')} for r in m['items']]==expected
    assert set(z.namelist())=={'manifesto.json',*[r['archive_name'] for r in m['items']]}
    for r in m['items']:
        b=z.read(r['archive_name'])
        assert b[:4]==b'RIFF' and b[8:12]==b'WAVE'
        assert len(b)==r['byte_size'] and hashlib.sha256(b).hexdigest()==r['sha256']
print(json.dumps(m))
`,
          file,
          account,
          JSON.stringify(items),
        ],
        { encoding: 'utf8', timeout: 15000 }
      )
    );
    await expect(
      page.locator('[data-recording-archive-delivered]')
    ).toBeVisible();
    await expect(downloadButton).toBeDisabled();
    expect(posts).toEqual([{ items }]);
    await capture('delivered');
    const raw = execFileSync(
      'bundle',
      [
        'exec',
        'rails',
        'runner',
        'script/jrc_call_center_recordings_evidence.rb',
        account,
      ],
      {
        cwd: process.env.GITHUB_WORKSPACE,
        env: process.env,
        encoding: 'utf8',
        timeout: 45000,
        maxBuffer: 256 * 1024,
      }
    );
    const audit = JSON.parse(raw.trim().split('\n').at(-1));
    expect(audit.source_sha).toBe(process.env.GITHUB_SHA);
    const receipts = audit.operations.filter(
      row =>
        row.changes.operation === 'download' && row.changes.archive_operation_id
    );
    expect(receipts).toHaveLength(2);
    expect(
      new Set(receipts.map(row => row.changes.archive_operation_id)).size
    ).toBe(1);
    expect(receipts.map(row => String(row.record_id)).sort()).toEqual(
      items.map(row => row.recording_id).sort()
    );
    expect(
      inspected.items.every(
        row =>
          row.byte_size === audit.media_bytes &&
          row.sha256 === audit.media_sha256
      )
    ).toBe(true);
    // The native viewer can listen but must never inherit download authority.
    await page.evaluate(
      auth =>
        sessionStorage.setItem(
          'synthetic-archive-profile',
          JSON.stringify(auth)
        ),
      target.scoped
    );
    await open();
    await expect(page.locator('[data-recording-select]')).toHaveCount(0);
    await expect(page.locator('[data-recording-archive-toolbar]')).toHaveCount(
      0
    );
    const denied = await page.request.post(
      `http://127.0.0.1:5387${archivePath}`,
      { headers: target.scoped, data: { items } }
    );
    expect(denied.status()).toBe(401);
    const forbidden = target.recordings.denied_unit;
    const mixed = await page.request.post(
      `http://127.0.0.1:5387${archivePath}`,
      {
        headers: target.operator,
        data: {
          items: [
            items[0],
            {
              call_session_id: items[0].call_session_id,
              recording_id: forbidden.id,
            },
          ],
        },
      }
    );
    expect(mixed.status()).toBe(404);
    expect((await mixed.json()).items).toBeUndefined();
    expect(errors).toEqual([]);
    expect(prohibited).toEqual([]);
    fs.writeFileSync(
      `.codex/call-center-native-e2e/${info.project.name}-recording-archive.json`,
      JSON.stringify(
        {
          sha: process.env.GITHUB_SHA,
          project: info.project.name,
          account_id: account,
          synthetic: true,
          actual_dark_theme: dark,
          selection: items,
          archive_sha256: sha256,
          manifest: inspected,
          explicit_review_before_request: true,
          single_UI_request_and_delivery: true,
          native_audit_receipts: receipts,
          viewer_without_download_status: denied.status(),
          mixed_denied_unit_status: mixed.status(),
          viewer_selection_hidden: true,
          contrast,
          screenshots,
          page_errors: errors,
          prohibited_requests: prohibited,
          external_PABX_homologated: false,
          whole_figure17_accepted: false,
        },
        null,
        2
      ) + '\n'
    );
  } catch (error) {
    await preserveNativeChildFailure(info, 'recording-archive', [page]).catch(
      () => null
    );
    throw error;
  } finally {
    await page.close();
  }
}
