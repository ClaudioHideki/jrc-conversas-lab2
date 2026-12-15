import { measureLocatorTextContrast } from './call-center-text-contrast.mjs';
import { expect } from './cc-native-test.mjs';
import fs from 'node:fs';
import { createHash, randomUUID } from 'node:crypto';

export const verifyNativeAudioOrdering = async (
  parent,
  info,
  target,
  foreign
) => {
  const page = await parent.context().newPage();
  try {
    await page.addInitScript(
      ({ auth, dark }) => {
        window.__SYNTHETIC_AUTH__ = auth;
        document.addEventListener('DOMContentLoaded', () => {
          document.documentElement.classList.toggle('dark', dark);
        });
      },
      { auth: target.administrator, dark: info.project.name.endsWith('dark') }
    );
    const endpoint = `http://127.0.0.1:5387/api/v1/accounts/${target.account_id}/jrc_contact_center/audio_assets`;
    const prefix = `SYNTHETIC order ${randomUUID().slice(0, 8)}`;
    const bytes = Buffer.alloc(16044);
    bytes.write('RIFF', 0);
    bytes.writeUInt32LE(bytes.length - 8, 4);
    bytes.write('WAVEfmt ', 8);
    bytes.writeUInt32LE(16, 16);
    bytes.writeUInt16LE(1, 20);
    bytes.writeUInt16LE(1, 22);
    bytes.writeUInt32LE(8000, 24);
    bytes.writeUInt32LE(16000, 28);
    bytes.writeUInt16LE(2, 32);
    bytes.writeUInt16LE(16, 34);
    bytes.write('data', 36);
    bytes.writeUInt32LE(bytes.length - 44, 40);
    const assets = [];
    for (const suffix of ['A', 'A', 'Z']) {
      const response = await page.request.post(endpoint, {
        headers: target.administrator,
        multipart: {
          unit_id: String(target.unit_id),
          'asset[name]': prefix + ' ' + suffix,
          idempotency_key: randomUUID(),
          file: {
            name: 'SYNTHETIC-order.wav',
            mimeType: 'audio/wav',
            buffer: bytes,
          },
        },
      });
      expect(response.status()).toBe(201);
      assets.push((await response.json()).item);
    }
    const route = `/app/accounts/${target.account_id}/contact-center/control-desk/audio?audio_unit=${target.unit_id}&audio_file_q=${encodeURIComponent(prefix)}&keep_context=owned`;
    await page.goto(route);
    const library = page.locator('[data-audio-asset-library]');
    const rows = library.locator('[data-audio-asset]');
    const ids = () =>
      rows.evaluateAll(elements =>
        elements.map(element => element.getAttribute('data-audio-asset'))
      );
    const ascending = assets.map(asset => String(asset.id));
    const descending = [...ascending].reverse();
    await expect.poll(ids).toEqual(ascending);
    const order = library.locator('[data-audio-file-sort]');
    await expect(order).toHaveValue('name_asc');
    await expect(
      library.getByLabel('Ordenar por', { exact: true })
    ).toBeVisible();
    const ordered = page.waitForResponse(response => {
      const url = new URL(response.url());
      return (
        url.pathname === new URL(endpoint).pathname &&
        url.searchParams.get('sort') === 'name_desc' &&
        response.request().method() === 'GET'
      );
    });
    await order.selectOption('name_desc');
    await library
      .locator('[data-audio-filter-form] button[type="submit"]')
      .click();
    const response = await ordered;
    expect(response.status()).toBe(200);
    expect((await response.json()).items.map(item => String(item.id))).toEqual(
      descending
    );
    await expect.poll(ids).toEqual(descending);
    const applied = new URL(page.url());
    expect(applied.searchParams.get('audio_file_sort')).toBe('name_desc');
    expect(applied.searchParams.get('audio_file_page')).toBe('1');
    expect(applied.searchParams.get('audio_unit')).toBe(String(target.unit_id));
    expect(applied.searchParams.get('keep_context')).toBe('owned');
    await page.reload();
    await expect(order).toHaveValue('name_desc');
    await expect.poll(ids).toEqual(descending);
    const isDark = await page
      .locator('html')
      .evaluate(element => element.classList.contains('dark'));
    expect(isDark).toBe(info.project.name.endsWith('dark'));
    const sortContrast = await measureLocatorTextContrast(order);
    expect(sortContrast.ratio).toBeGreaterThanOrEqual(4.5);
    const overflow = await page.evaluate(
      () => document.documentElement.scrollWidth > innerWidth
    );
    expect(overflow).toBe(false);
    const screenshot = `.codex/call-center-native-e2e/${info.project.name}-audio-native-ordering.png`;
    await page.screenshot({ path: screenshot, fullPage: true });
    const clearing = page.waitForResponse(response => {
      const url = new URL(response.url());
      return (
        url.pathname === new URL(endpoint).pathname &&
        !url.searchParams.get('sort') &&
        !url.searchParams.get('q') &&
        response.request().method() === 'GET'
      );
    });
    await library
      .getByRole('button', { name: 'Limpar busca de áudios', exact: true })
      .click();
    const cleared = await clearing;
    expect(cleared.status()).toBe(200);
    const clearedIds = (await cleared.json()).items.map(item =>
      String(item.id)
    );
    await expect.poll(ids).toEqual(clearedIds);
    await expect(order).toHaveValue('name_asc');
    await expect
      .poll(() => new URL(page.url()).searchParams.has('audio_file_sort'))
      .toBe(false);
    expect(new URL(page.url()).searchParams.get('audio_unit')).toBe(
      String(target.unit_id)
    );
    expect(new URL(page.url()).searchParams.get('keep_context')).toBe('owned');
    const denied = await page.request.get(endpoint, {
      headers: target.operator,
      params: { unit_id: target.unit_id, sort: 'name_desc' },
    });
    expect(denied.status()).toBe(401);
    const other = await page.request.get(
      `http://127.0.0.1:5387/api/v1/accounts/${foreign.account_id}/jrc_contact_center/audio_assets`,
      {
        headers: target.administrator,
        params: { unit_id: foreign.unit_id, sort: 'name_desc' },
      }
    );
    expect([401, 403, 404]).toContain(other.status());
    expect(await other.text()).not.toContain(prefix);
    fs.writeFileSync(
      `.codex/call-center-native-e2e/${info.project.name}-audio-native-ordering.json`,
      JSON.stringify(
        {
          sha: process.env.GITHUB_SHA,
          project: info.project.name,
          synthetic: true,
          account_id: String(target.account_id),
          unit_id: String(target.unit_id),
          own_authenticated_page: true,
          actual_postgresql_and_native_uploads: true,
          source_bytes_sha256: createHash('sha256').update(bytes).digest('hex'),
          ascending_ids: ascending,
          descending_ids: descending,
          persisted_after_reload: true,
          clear_restored_default: true,
          cleared_native_rows_match: true,
          unit_preserved: true,
          operator_denied: denied.status(),
          foreign_account_denied: other.status(),
          actual_dark: isDark,
          sort_text_contrast_ratio: sortContrast.ratio,
          horizontal_overflow: overflow,
          screenshot,
          external_homologation: false,
        },
        null,
        2
      )
    );
  } finally {
    await page.close();
  }
};
