import { expect } from '@playwright/test';
import fs from 'node:fs';
import {
  isBrowserApiPathResponse,
  isBrowserApiResponse,
} from './call-center-browser-api.mjs';

// Extends the existing real IVR CRUD scenario; no extra synthetic API or provider command.
export async function verifyNativeIvrTemplate(page, info, target) {
  const prefix = `/api/v1/accounts/${target.account_id}/jrc_contact_center/ivr_drafts`;
  const endpoint = `http://127.0.0.1:5387${prefix}`;
  const name = `SYNTHETIC template ${info.project.name}`;
  await page.locator('[data-ivr-new]').click();
  const dialog = page.getByRole('dialog');
  await expect(dialog.locator('[data-ivr-templates]')).toBeVisible();
  await expect(dialog.locator('[data-ivr-template]')).toHaveCount(3);
  await dialog.locator('#ivr-name').fill(name);
  await dialog
    .locator('#ivr-unit')
    .selectOption(String(target.allowed_unit_id));
  await page.screenshot({
    path: `.codex/call-center-native-e2e/${info.project.name}-ivr-templates.png`,
    fullPage: false,
  });
  await dialog.locator('[data-ivr-template="queue"]').click();
  await expect(dialog.locator('[data-ivr-templates]')).toHaveCount(0);
  await expect(dialog.locator('#ivr-start')).toHaveValue('queue');
  await expect(dialog.getByLabel('Fila', { exact: true })).toHaveValue('');

  const observe = method =>
    page.waitForResponse(response =>
      isBrowserApiResponse(response, page.url(), endpoint, method)
    );
  const rejected = observe('POST');
  await dialog.locator('[data-ivr-save]').click();
  expect((await rejected).status()).toBe(422);
  await expect(dialog.locator('[data-ivr-saved]')).toHaveCount(0);
  await expect(dialog.locator('#ivr-name')).toHaveValue(name);
  await expect(dialog.locator('#ivr-start')).toHaveValue('queue');
  await dialog
    .getByLabel('Fila', { exact: true })
    .selectOption(String(target.queue_id));
  const saved = observe('POST');
  await dialog.locator('[data-ivr-save]').click();
  const response = await saved;
  expect(response.status()).toBe(201);
  const item = (await response.json()).item;
  await expect(dialog.locator('[data-ivr-saved]')).toBeVisible();
  await dialog.getByRole('button', { name: 'Fechar', exact: true }).click();
  // The enclosing CRUD case intentionally retains its original name filter.
  // Select this new template through the real filter before testing reload.
  await page.locator('#ivr-search').fill(name);
  const filtered = page.waitForResponse(
    response =>
      isBrowserApiPathResponse(response, page.url(), endpoint, 'GET') &&
      new URL(response.url()).searchParams.get('q') === name
  );
  await page
    .getByRole('button', { name: 'Aplicar filtros', exact: true })
    .click();
  const listed = await filtered;
  expect(listed.status()).toBe(200);
  expect((await listed.json()).items.map(row => row.id)).toEqual([item.id]);
  await page.reload();
  await page
    .locator(`[data-ivr-draft="${item.id}"]`)
    .getByRole('button')
    .click();
  await expect(dialog.locator('#ivr-name')).toHaveValue(name);
  await expect(dialog.locator('#ivr-start')).toHaveValue('queue');
  await expect(dialog.getByLabel('Fila', { exact: true })).toHaveValue(
    String(target.queue_id)
  );
  await expect(dialog.locator('[data-ivr-templates]')).toHaveCount(0);
  const persisted = await page.request.get(
    `http://127.0.0.1:5387${prefix}/${item.id}`,
    {
      headers: target.administrator,
    }
  );
  expect(persisted.status()).toBe(200);
  const stored = (await persisted.json()).item;
  expect(stored.definition).toEqual({
    schema_version: 1,
    start: 'queue',
    nodes: [{ id: 'queue', type: 'queue', queue_id: String(target.queue_id) }],
  });
  expect(stored.status).toBe('draft');
  expect(stored.revision).toBe(1);
  expect(
    await page.evaluate(
      () => document.documentElement.scrollWidth <= innerWidth
    )
  ).toBe(true);
  await expect(page.locator('html')).toHaveClass(
    info.project.name.endsWith('dark') ? /dark/ : /^(?!.*\bdark\b).*$/
  );
  await page.screenshot({
    path: `.codex/call-center-native-e2e/${info.project.name}-ivr-template-persisted.png`,
    fullPage: false,
  });
  fs.writeFileSync(
    `.codex/call-center-native-e2e/${info.project.name}-ivr-template-native.json`,
    JSON.stringify({
      synthetic: true,
      native_persistence_verified: true,
      missing_authorized_queue_rejected: true,
      native_filter_reopened_template_verified: true,
      draft_id: item.id,
      unit_id: String(target.allowed_unit_id),
      revision: stored.revision,
      provider_applied: false,
    })
  );
  await dialog.getByRole('button', { name: 'Fechar', exact: true }).click();
}
