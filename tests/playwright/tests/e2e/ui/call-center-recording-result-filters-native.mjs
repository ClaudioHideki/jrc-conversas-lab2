import { openNativeRecordingList } from './call-center-native-recording-navigation.mjs';
import { expect } from '@playwright/test';
import fs from 'node:fs';
import { measureLocatorTextContrast } from './call-center-text-contrast.mjs';

// The original recordings browser case supplies its real authenticated page.
// No fake response, provider call, new seed or permission is introduced.
export async function verifyNativeRecordingResultFilters(page, info, target) {
  const account = String(target.account_id);
  const base = `/api/v1/accounts/${account}/jrc_contact_center/recordings`;
  const screenshots = [];
  const result = page.locator('[data-recordings-filter="status"]');
  const direction = page.locator('[data-recordings-filter="direction"]');
  const responseFor = criteria =>
    page.waitForResponse(response => {
      const url = new URL(response.url());
      return (
        response.request().method() === 'GET' &&
        url.pathname === base &&
        Object.entries(criteria).every(
          ([key, value]) => url.searchParams.get(key) === String(value)
        )
      );
    });
  const capture = async name => {
    expect(
      await page.evaluate(
        () => document.documentElement.scrollWidth <= innerWidth
      )
    ).toBe(true);
    const dark = await page.evaluate(() =>
      document.documentElement.classList.contains('dark')
    );
    expect(dark).toBe(info.project.name.endsWith('dark'));
    const path = `.codex/call-center-native-e2e/${info.project.name}-recording-result-${name}.png`;
    await page.screenshot({ path, fullPage: true });
    screenshots.push(path);
  };
  await openNativeRecordingList(page, {
    url: `/app/accounts/${account}/contact-center/gravacoes?native_navigation=1&synthetic_filter_context=preserved`,
    accountId: account,
    total: 21,
    rows: 20,
  });
  await result.selectOption('answered');
  await direction.selectOption('inbound');
  const firstResponse = responseFor({
    status: 'answered',
    direction: 'inbound',
    page: 1,
  });
  await page
    .locator('[data-scoped-recordings] form button[type="submit"]')
    .click();
  const first = await firstResponse;
  expect(first.status()).toBe(200);
  const page1 = await first.json();
  expect(page1.meta).toMatchObject({ page: 1, total: 21, pages: 2 });
  expect(page1.summary.total).toBe(21);
  expect(page1.items).toHaveLength(20);
  expect(
    page1.items.every(
      row => row.status === 'answered' && row.direction === 'inbound'
    )
  ).toBe(true);
  const contrast = await measureLocatorTextContrast(result.locator('..'));
  expect(contrast.ratio).toBeGreaterThanOrEqual(4.5);
  await capture('native-filtered-list');
  const nextButton = page
    .getByRole('navigation', { name: 'Gestão de gravações', exact: true })
    .getByRole('button', { name: 'Próxima', exact: true });
  await expect(nextButton).toHaveCount(1);
  await expect(nextButton).toBeEnabled();
  const nextResponse = responseFor({
    status: 'answered',
    direction: 'inbound',
    page: 2,
  });
  await nextButton.click();
  const next = await nextResponse;
  expect(next.status()).toBe(200);
  const page2 = await next.json();
  expect(page2.meta).toMatchObject({ page: 2, total: 21, pages: 2 });
  expect(page2.summary).toEqual(page1.summary);
  expect(page2.items).toHaveLength(1);
  const ids = [...page1.items, ...page2.items].map(row => row.id);
  expect(new Set(ids).size).toBe(21);
  const reloadResponse = responseFor({
    status: 'answered',
    direction: 'inbound',
    page: 2,
  });
  await page.reload();
  expect((await reloadResponse).status()).toBe(200);
  await expect(page.locator('[data-recording-row]')).toHaveCount(1);
  await expect(result).toHaveValue('answered');
  await expect(direction).toHaveValue('inbound');
  expect(new URL(page.url()).searchParams.get('synthetic_filter_context')).toBe(
    'preserved'
  );
  await result.selectOption('busy');
  const emptyResponse = responseFor({
    status: 'busy',
    direction: 'inbound',
    page: 1,
  });
  await page
    .locator('[data-scoped-recordings] form button[type="submit"]')
    .click();
  const empty = await emptyResponse;
  expect(empty.status()).toBe(200);
  const zero = await empty.json();
  expect(zero.items).toEqual([]);
  expect(zero.meta.total).toBe(0);
  expect(zero.summary.total).toBe(0);
  expect(zero.summary.duration_seconds).toBe(null);
  await expect(page.locator('[data-recording-row]')).toHaveCount(0);
  await capture('real-zero-filtered-result');
  const clearResponse = responseFor({ page: 1 });
  await page
    .getByRole('button', { name: 'Limpar filtros', exact: true })
    .click();
  const cleared = await clearResponse;
  expect(cleared.status()).toBe(200);
  expect((await cleared.json()).meta.total).toBe(21);
  await expect(page.locator('[data-recording-row]')).toHaveCount(20);
  await expect(result).toHaveValue('');
  await expect(direction).toHaveValue('');
  expect(new URL(page.url()).searchParams.has('recordings_status')).toBe(false);
  expect(new URL(page.url()).searchParams.has('recordings_direction')).toBe(
    false
  );
  expect(new URL(page.url()).searchParams.get('synthetic_filter_context')).toBe(
    'preserved'
  );
  const denied = await page.request.get(base, {
    headers: target.operator,
    params: {
      status: 'answered',
      direction: 'inbound',
      unit_id: target.denied_unit_id,
    },
  });
  expect(denied.status()).toBe(404);
  const nativeNames = [page1.items[0].unit_name, page1.items[0].queue_name];
  await expect(page.locator('[data-acw-rule-target]')).toHaveCount(3);
  nativeNames.forEach(name => {
    expect(typeof name).toBe('string');
    expect(name.trim()).not.toBe('');
  });
  await Promise.all(
    nativeNames.map(name =>
      expect(
        page
          .locator('[data-acw-rule-target] select')
          .getByRole('option', { name, exact: true })
      ).toHaveCount(1)
    )
  );
  const deniedURL = new URL(page.url());
  deniedURL.searchParams.set(
    'recordings_unit_id',
    String(target.denied_unit_id)
  );
  const uiRefusal = responseFor({ unit_id: target.denied_unit_id });
  await page.goto(deniedURL.toString());
  const refused = await uiRefusal;
  expect(refused.status()).toBe(404);
  await expect(page.locator('[data-acw-rule-target]')).toHaveCount(0);
  await expect(page.locator('[data-recording-customer-filter]')).toHaveCount(0);
  await expect(page.locator('[data-recording-company-filter]')).toHaveCount(0);
  await expect(page.locator('[data-recording-row]')).toHaveCount(0);
  await Promise.all(
    nativeNames.map(name =>
      expect(page.locator('[data-scoped-recordings]')).not.toContainText(name)
    )
  );
  await capture('native-server-denial-withdrawn-filter-names');
  const recoveryResponse = responseFor({ page: 1 });
  await page
    .getByRole('button', { name: 'Limpar filtros', exact: true })
    .click();
  const recovered = await recoveryResponse;
  expect(recovered.status()).toBe(200);
  expect((await recovered.json()).meta.total).toBe(21);
  await expect(page.locator('[data-recording-row]')).toHaveCount(20);
  await expect(page.locator('[data-acw-rule-target]')).toHaveCount(3);
  await Promise.all(
    nativeNames.map(name =>
      expect(
        page
          .locator('[data-acw-rule-target] select')
          .getByRole('option', { name, exact: true })
      ).toHaveCount(1)
    )
  );
  expect(new URL(page.url()).searchParams.has('recordings_unit_id')).toBe(
    false
  );
  fs.writeFileSync(
    `.codex/call-center-native-e2e/${info.project.name}-recording-result-filters.json`,
    JSON.stringify(
      {
        sha: process.env.GITHUB_SHA,
        project: info.project.name,
        account_id: account,
        synthetic: true,
        actual_dark_theme: info.project.name.endsWith('dark'),
        native_page_one: page1.meta,
        native_page_two: page2.meta,
        same_scoped_period_summary_before_pagination: page1.summary,
        distinct_native_ids: ids,
        filters_and_second_page_restored_by_native_reload: true,
        real_empty_result: zero.summary,
        explicit_clear_preserved_other_navigation: true,
        denied_unit_status: denied.status(),
        actual_UI_denied_unit_status: refused.status(),
        actual_UI_filter_names_withdrawn_after_server_denial: true,
        actual_UI_explicit_clear_recovery_status: recovered.status(),
        actual_UI_filter_names_reloaded_after_explicit_clear: true,
        contrast,
        screenshots,
        new_provider_operation: false,
        whole_figure_accepted: false,
      },
      null,
      2
    ) + '\n'
  );
}
