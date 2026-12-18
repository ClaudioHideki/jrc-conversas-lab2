import { expect } from '@playwright/test';
import { isNativeRecordingListResponse } from './call-center-browser-api.mjs';

// Navigation completion does not mean the authenticated Rails body has arrived.
// Keep the exact native cohort and DOM assertions after both asynchronous boundaries.
export async function openNativeRecordingList(
  page,
  { url, accountId, total, rows, ids = null, reload = false }
) {
  const account = String(accountId);
  const expected = new URL(url, 'http://127.0.0.1:5386');
  const expectedPage = expected.searchParams.get('recordings_page') || '1';
  const loaded = page.waitForResponse(response =>
    isNativeRecordingListResponse(response, expected.href, account)
  );
  if (reload) await page.reload();
  else await page.goto(url);
  const response = await loaded;
  expect(response.status()).toBe(200);
  const body = await response.json();
  expect(String(body.account_id)).toBe(account);
  expect(body.meta).toMatchObject({ page: Number(expectedPage), per_page: 20, total });
  expect(body.items).toHaveLength(rows);
  if (ids) expect(body.items.map(row => row.id)).toEqual(ids);
  await expect(page.locator('[data-recording-row]')).toHaveCount(rows);
  return body;
}
