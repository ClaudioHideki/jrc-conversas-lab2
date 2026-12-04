import fs from 'node:fs';
import { expect } from '@playwright/test';
import { measureLocatorTextContrast as contrast } from './call-center-text-contrast.mjs';

export async function verifyNativeReports(page, info, session) {
  const source = `http://127.0.0.1:5387/api/v1/accounts/${session.account_id}/jrc_contact_center/reports/summary`;
  const route = `/app/accounts/${session.account_id}/contact-center/relatorios?native_navigation=1`;
  const waitSummary = () =>
    page.waitForResponse(
      response =>
        new URL(response.url()).pathname === new URL(source).pathname &&
        response.request().method() === 'GET'
    );
  const initial = waitSummary();
  await page.goto(route);
  expect((await initial).status()).toBe(200);
  const report = page.locator('[data-native-reports]');
  await expect(report).toBeVisible();
  await expect(report.getByText('Demonstração', { exact: true })).toHaveCount(
    0
  );
  await report.locator('[data-report-from]').fill('2001-01-01');
  await report.locator('[data-report-to]').fill('2001-01-01');
  const observed = waitSummary();
  await report.getByRole('button', { name: 'Aplicar', exact: true }).click();
  const response = await observed;
  expect(response.status()).toBe(200);
  const body = await response.json();
  expect(String(body.account_id)).toBe(String(session.account_id));
  expect(body.metrics).toMatchObject({
    from: '2001-01-01',
    to: '2001-01-01',
    offered_count: 13,
    answered_count: 9,
    abandoned_count: 4,
    tma_seconds: '62.5',
  });
  const values = report.locator('article strong');
  await expect(values).toHaveText(['13', '4', '01:02', '—']);
  await expect(report).toContainText(
    'Fatos locais de 2001-01-01 a 2001-01-01.'
  );
  const exported = report.getByRole('button', {
    name: 'Exportar',
    exact: true,
  });
  await expect(exported).toBeDisabled();
  await expect(report).toContainText(
    'Exportação deste resumo ainda indisponível'
  );
  const observedContrast = await contrast(values.first());
  expect(observedContrast.ratio).toBeGreaterThanOrEqual(4.5);
  const overflow = await page.evaluate(
    () => document.documentElement.scrollWidth > innerWidth
  );
  expect(overflow).toBe(false);
  const actualDark = await page.evaluate(() =>
    document.documentElement.classList.contains('dark')
  );
  expect(actualDark).toBe(info.project.name.endsWith('dark'));
  const screenshot = `.codex/call-center-native-e2e/${info.project.name}-native-reports-period.png`;
  await page.screenshot({ path: screenshot, fullPage: true });

  await report.locator('[data-report-from]').fill('2001-02-01');
  await report.locator('[data-report-to]').fill('2001-02-01');
  const empty = waitSummary();
  await report.getByRole('button', { name: 'Aplicar', exact: true }).click();
  const emptyResponse = await empty;
  expect(emptyResponse.status()).toBe(200);
  const emptyMetrics = (await emptyResponse.json()).metrics;
  expect(emptyMetrics).toMatchObject({
    offered_count: 0,
    abandoned_count: 0,
    tma_seconds: null,
  });
  await expect(values).toHaveText(['0', '0', '—', '—']);
  const denied = await page.request.get(source, { headers: session.viewer });
  expect(denied.status()).toBe(401);
  fs.writeFileSync(
    `.codex/call-center-native-e2e/${info.project.name}-native-reports-period.json`,
    JSON.stringify(
      {
        sha: process.env.GITHUB_SHA,
        project: info.project.name,
        synthetic: true,
        account_id: session.account_id,
        metrics: body.metrics,
        empty_metrics: emptyMetrics,
        native_SQL_and_authenticated_HTTP: true,
        native_decimal_string_rendered_as_duration: true,
        foreign_account_fact_excluded: true,
        denied_without_reports_status: denied.status(),
        observed_contrast: observedContrast,
        horizontal_overflow: overflow,
        actual_dark_theme: actualDark,
        screenshot,
        external_PABX_or_Nico_homologated: false,
      },
      null,
      2
    )
  );
}
