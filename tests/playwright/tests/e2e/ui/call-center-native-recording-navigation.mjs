import { expect } from '@playwright/test';

// Navigation completion does not mean the authenticated Rails body has arrived.
// Keep the exact native cohort and DOM assertions after both asynchronous boundaries.
export async function openNativeRecordingList(
  page,
  { url, accountId, total, rows, ids = null }
) {
  const account = String(accountId);
  const expected = new URL(url, 'http://127.0.0.1:5386');
  const loaded = page.waitForResponse(response => {
    const actual = new URL(response.url());
    return (
      ['http://127.0.0.1:5386', 'http://127.0.0.1:5387'].includes(actual.origin) &&
      response.request().method() === 'GET' &&
      actual.pathname ===
        `/api/v1/accounts/${account}/jrc_contact_center/recordings` &&
      (actual.searchParams.get('q') || '') ===
        (expected.searchParams.get('recordings_q') || '')
    );
  });
  await page.goto(url);
  const response = await loaded;
  expect(response.status()).toBe(200);
  const body = await response.json();
  expect(String(body.account_id)).toBe(account);
  expect(body.meta).toMatchObject({ page: 1, per_page: 20, total });
  expect(body.items).toHaveLength(rows);
  if (ids) expect(body.items.map(row => row.id)).toEqual(ids);
  await expect(page.locator('[data-recording-row]')).toHaveCount(rows);
  return body;
}
