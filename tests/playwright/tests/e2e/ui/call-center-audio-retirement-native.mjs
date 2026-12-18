import { expect } from './cc-native-test.mjs';
import { measureLocatorTextContrast } from './call-center-text-contrast.mjs';
import fs from 'node:fs';
import { createHash, randomUUID } from 'node:crypto';

// A fresh owned native file per mode; never retire a source used by another scenario.
export async function verifyNativeAudioRetirement(
  parent,
  info,
  target,
  foreign
) {
  const page = await parent.context().newPage();
  const providerWrites = [];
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
    page.on('request', request => {
      const path = new URL(request.url()).pathname;
      if (
        /\/(commands|sync_calls|telephony_integration|call_recordings)(?:[/?]|$)/.test(
          path
        ) &&
        !['GET', 'HEAD'].includes(request.method())
      )
        providerWrites.push(path);
    });
    const own =
      'http://127.0.0.1:5387/api/v1/accounts/' +
      target.account_id +
      '/jrc_contact_center';
    const endpoint = own + '/audio_assets';
    const prefix = new URL(endpoint).pathname;
    const name =
      'SYNTHETIC retirement ' +
      info.project.name +
      ' ' +
      randomUUID().slice(0, 8);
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
    const expectedDigest = createHash('sha256').update(bytes).digest('hex');
    const createOwnedAudio = audioName =>
      page.request.post(endpoint, {
        headers: target.administrator,
        multipart: {
          unit_id: String(target.unit_id),
          'asset[name]': audioName,
          idempotency_key: randomUUID(),
          file: {
            name: 'SYNTHETIC-retirement.wav',
            mimeType: 'audio/wav',
            buffer: bytes,
          },
        },
      });
    const created = await createOwnedAudio(name + ' selected A');
    expect(created.status()).toBe(201);
    const asset = (await created.json()).item;
    expect(asset.catalog_state).toBe('active');
    expect(asset.latest_version.sha256).toBe(expectedDigest);
    const secondCreated = await createOwnedAudio(name + ' selected B');
    expect(secondCreated.status()).toBe(201);
    const second = (await secondCreated.json()).item;
    const other = await createOwnedAudio(name + ' unselected');
    expect(other.status()).toBe(201);
    const unselected = (await other.json()).item;
    const version = asset.latest_version;
    const byId = endpoint + '/' + asset.id;
    const retirementPath = new URL(own).pathname + '/audio_catalog_retirements';
    const route =
      '/app/accounts/' +
      target.account_id +
      '/contact-center/control-desk/audio?audio_unit=' +
      target.unit_id +
      '&audio_file_q=' +
      encodeURIComponent(name) +
      '&keep_context=retirement';
    const firstRead = page.waitForResponse(
      response =>
        new URL(response.url()).pathname === prefix &&
        response.request().method() === 'GET' &&
        new URL(response.url()).searchParams.get('q') === name
    );
    await page.goto(route);
    expect((await firstRead).status()).toBe(200);
    const library = page.locator('[data-audio-asset-library]');
    const row = library.locator('[data-audio-asset="' + asset.id + '"]');
    await expect(row).toBeVisible();
    await library
      .locator('[data-audio-selection-purpose]')
      .selectOption('organize');
    await library
      .locator('[data-audio-archive-select="' + asset.id + '"]')
      .check();
    await library
      .locator('[data-audio-archive-select="' + second.id + '"]')
      .check();
    const fresh = page.waitForResponse(
      response =>
        new URL(response.url()).pathname === prefix + '/' + asset.id &&
        response.request().method() === 'GET'
    );
    await library.locator('[data-retire-selected-audio-assets]').click();
    expect((await fresh).status()).toBe(200);
    const dialog = page.getByRole('dialog');
    await expect(
      dialog.locator('[data-audio-catalog-retirement-dialog]')
    ).toBeVisible();
    await expect(
      dialog.locator('[data-audio-catalog-retirement-name]')
    ).toHaveText([asset.name, second.name]);
    await expect(dialog).toContainText(
      'Arquivos, versões, histórico e vínculos atuais serão preservados'
    );
    const confirm = dialog.getByRole('button', {
      name: 'Confirmar retirada',
      exact: true,
    });
    await expect(confirm).toBeDisabled();
    await dialog.locator('[data-review-audio-catalog-retirement]').check();
    await expect(confirm).toBeEnabled();
    const theme = await page
      .locator('html')
      .evaluate(node => node.classList.contains('dark'));
    expect(theme).toBe(info.project.name.endsWith('dark'));
    expect(
      await page.evaluate(
        () => document.documentElement.scrollWidth > innerWidth
      )
    ).toBe(false);
    const labelContrast = await measureLocatorTextContrast(
      dialog.locator('[data-audio-catalog-retirement-name]').first()
    );
    expect(labelContrast.ratio).toBeGreaterThanOrEqual(4.5);
    const reviewScreenshot =
      '.codex/call-center-native-e2e/' +
      info.project.name +
      '-audio-retirement-reviewed.png';
    await page.screenshot({ path: reviewScreenshot, fullPage: false });
    const write = page.waitForResponse(
      response =>
        new URL(response.url()).pathname === retirementPath &&
        response.request().method() === 'POST'
    );
    const refreshed = page.waitForResponse(
      response =>
        new URL(response.url()).pathname === prefix &&
        response.request().method() === 'GET' &&
        new URL(response.url()).searchParams.get('q') === name
    );
    await confirm.click();
    const written = await write;
    expect(written.status()).toBe(201);
    const receipt = await written.json();
    expect(receipt).toMatchObject({
      account_id: String(target.account_id),
      files_preserved: true,
      references_preserved: true,
      provider_applied: false,
      replayed: false,
    });
    expect(receipt.items.map(item => item.id)).toEqual([asset.id, second.id]);
    for (const source of [asset, second]) {
      const item = receipt.items.find(value => value.id === source.id);
      expect(item).toMatchObject({
        id: source.id,
        unit_id: String(target.unit_id),
        revision: source.revision,
        catalog_state: 'retired',
      });
      expect(Number.isFinite(Date.parse(item.catalog_retired_at))).toBe(true);
    }
    expect((await refreshed).status()).toBe(200);
    await expect(dialog).not.toBeVisible();
    await expect(row).toHaveCount(0);
    await expect(
      library.locator('[data-audio-asset="' + second.id + '"]')
    ).toHaveCount(0);
    await expect(
      library.locator('[data-audio-asset="' + unselected.id + '"]')
    ).toBeVisible();
    const untouched = await page.request.get(endpoint + '/' + unselected.id, {
      headers: target.administrator,
    });
    expect(untouched.status()).toBe(200);
    expect((await untouched.json()).item).toEqual(unselected);
    const state = library.locator('[data-audio-file-catalog-state]');
    await state.selectOption('retired');
    const retiredList = page.waitForResponse(
      response =>
        new URL(response.url()).pathname === prefix &&
        new URL(response.url()).searchParams.get('catalog_state') === 'retired'
    );
    await library
      .locator('[data-audio-filter-form] button[type="submit"]')
      .click();
    const listed = await retiredList;
    expect(listed.status()).toBe(200);
    expect((await listed.json()).items.map(item => item.id)).toEqual([
      asset.id,
      second.id,
    ]);
    await expect(row).toBeVisible();
    await expect(row.locator('[data-audio-catalog-retired]')).toBeVisible();
    for (const action of ['edit', 'replace', 'copy', 'retire']) {
      await expect(
        row.locator('[data-' + action + '-audio-asset="' + asset.id + '"]')
      ).toHaveCount(0);
    }
    expect(new URL(page.url()).searchParams.get('keep_context')).toBe(
      'retirement'
    );
    await page.reload();
    await expect(state).toHaveValue('retired');
    await expect(row).toBeVisible();
    const historyResponse = page.waitForResponse(
      response =>
        new URL(response.url()).pathname ===
          prefix + '/' + asset.id + '/versions' &&
        response.request().method() === 'GET'
    );
    await row.locator('[data-audio-asset-history="' + asset.id + '"]').click();
    const history = await historyResponse;
    expect(history.status()).toBe(200);
    expect((await history.json()).items.map(item => item.id)).toEqual([
      version.id,
    ]);
    await expect(page.getByRole('dialog')).toBeVisible();
    const historyScreenshot =
      '.codex/call-center-native-e2e/' +
      info.project.name +
      '-audio-retirement-history.png';
    await page.screenshot({ path: historyScreenshot, fullPage: false });
    const bytesResponse = await page.request.get(
      byId + '/versions/' + version.id + '/bytes',
      { headers: target.administrator }
    );
    expect(bytesResponse.status()).toBe(200);
    const actualDigest = createHash('sha256')
      .update(await bytesResponse.body())
      .digest('hex');
    expect(actualDigest).toBe(expectedDigest);
    const current = await page.request.get(byId, {
      headers: target.administrator,
    });
    expect(current.status()).toBe(200);
    expect((await current.json()).item).toMatchObject({
      id: asset.id,
      latest_version: { id: version.id, sha256: expectedDigest },
      catalog_state: 'retired',
    });
    const preservedSecond = await page.request.get(
      endpoint +
        '/' +
        second.id +
        '/versions/' +
        second.latest_version.id +
        '/bytes',
      { headers: target.administrator }
    );
    expect(preservedSecond.status()).toBe(200);
    expect(
      createHash('sha256')
        .update(await preservedSecond.body())
        .digest('hex')
    ).toBe(expectedDigest);
    const selectedReplay = await page.request.post(
      own + '/audio_catalog_retirements',
      { headers: target.administrator, data: written.request().postDataJSON() }
    );
    expect(selectedReplay.status()).toBe(200);
    expect((await selectedReplay.json()).replayed).toBe(true);
    const replay = await page.request.post(byId + '/catalog_retirement', {
      headers: target.administrator,
      data: { expected_revision: asset.revision, reviewed: true },
    });
    expect(replay.status()).toBe(200);
    expect((await replay.json()).replayed).toBe(true);
    const denied = await page.request.get(byId, { headers: foreign });
    expect(denied.status()).toBe(401);
    expect((await denied.text()).includes(name)).toBe(false);
    expect(providerWrites).toEqual([]);
    fs.writeFileSync(
      '.codex/call-center-native-e2e/' +
        info.project.name +
        '-audio-retirement-native.json',
      JSON.stringify({
        product_base: process.env.GITHUB_SHA,
        project: info.project.name,
        synthetic: true,
        account_id: String(target.account_id),
        unit_id: String(target.unit_id),
        asset_id: asset.id,
        version_id: version.id,
        actual_dark_theme: theme,
        horizontal_overflow: false,
        label_contrast: labelContrast.ratio,
        expected_bytes_sha256: expectedDigest,
        actual_preserved_bytes_sha256: actualDigest,
        catalogue_retirement_status: written.status(),
        idempotent_replay_status: replay.status(),
        foreign_account_status: denied.status(),
        native_history_count: 1,
        physical_file_preserved: true,
        selected_asset_ids: [asset.id, second.id],
        atomic_selection_replayed: true,
        unselected_asset_preserved: unselected.id,
        provider_writes: providerWrites,
        external_homologation: false,
        existing_reference_preservation_requires_native_Rails_link_regressions: true,
        screenshots: [reviewScreenshot, historyScreenshot],
      })
    );
  } finally {
    await page.close();
  }
}
