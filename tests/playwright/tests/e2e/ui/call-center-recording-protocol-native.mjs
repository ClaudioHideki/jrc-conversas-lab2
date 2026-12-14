import { expect } from '@playwright/test';
import fs from 'node:fs';
import {
  observeNativeChild,
  preserveNativeChildFailure,
} from './call-center-native-child-failure.mjs';
import { measureLocatorTextContrast } from './call-center-text-contrast.mjs';

// Invoked only after the existing native form has committed its real Ticket.
// This extension is read-only and grants no Service Desk or report permission.
export async function verifyNativeRecordingProtocol(
  parent,
  info,
  target,
  ticketId
) {
  const pages = [];
  const account = String(target.account_id);
  const record = target.recordings.allowed;
  const root = `/api/v1/accounts/${account}/jrc_contact_center/recordings`;
  const protocol = `#${ticketId}`;
  const errors = [];
  const prohibited = [];
  const screenshots = [];
  const dark = info.project.name.endsWith('dark');
  const open = async headers => {
    const page = await parent.context().newPage();
    pages.push(page);
    observeNativeChild(page);
    page.on('pageerror', error => errors.push(error.message));
    await page.addInitScript(
      ({ auth, isDark }) => {
        Reflect.set(window, '__SYNTHETIC_AUTH__', auth);
        document.addEventListener('DOMContentLoaded', () =>
          document.documentElement.classList.toggle('dark', isDark)
        );
      },
      { auth: headers, isDark: dark }
    );
    await page.route('**/*', route => {
      const request = route.request();
      const url = new URL(request.url());
      const outside =
        ['http:', 'https:'].includes(url.protocol) &&
        !['http://127.0.0.1:5386', 'http://127.0.0.1:5387'].includes(
          url.origin
        );
      if (outside || !['GET', 'HEAD'].includes(request.method())) {
        prohibited.push(`${request.method()} ${url.pathname}`);
        return route.abort('blockedbyclient');
      }
      return route.continue();
    });
    // A new native graph may still be loading its authenticated Rails list
    // after navigation. Wait for that exact response and its body before the
    // unchanged UI assertion; neither API headers nor page load prove rows.
    const loaded = page.waitForResponse(response => {
      const url = new URL(response.url());
      return (
        ['http://127.0.0.1:5386', 'http://127.0.0.1:5387'].includes(url.origin) &&
        response.request().method() === 'GET' &&
        url.pathname === root
      );
    });
    await page.goto(
      `/app/accounts/${account}/contact-center/gravacoes?native_navigation=1`
    );
    const response = await loaded;
    expect(response.status()).toBe(200);
    const body = await response.json();
    expect(String(body.account_id)).toBe(account);
    expect(body.meta).toMatchObject({ page: 1, per_page: 20, total: 21 });
    expect(body.items).toHaveLength(20);
    await expect(page.locator('[data-recording-row]')).toHaveCount(20);
    return page;
  };
  const pending = (page, quality, value) =>
    page.waitForResponse(response => {
      const url = new URL(response.url());
      return (
        response.request().method() === 'GET' &&
        url.pathname === root + (quality ? '/quality_report' : '') &&
        url.searchParams.get('ticket_protocol') === value
      );
    });
  const capture = async (page, stage) => {
    expect(
      await page.evaluate(
        () => document.documentElement.scrollWidth <= innerWidth
      )
    ).toBe(true);
    expect(
      await page.evaluate(() =>
        document.documentElement.classList.contains('dark')
      )
    ).toBe(dark);
    const path = `.codex/call-center-native-e2e/${info.project.name}-recording-protocol-${stage}.png`;
    await page.screenshot({ path, fullPage: true });
    screenshots.push(path);
  };
  try {
    const page = await open(target.operator);
    const nativeRows = await parent.request.get(
      `http://127.0.0.1:5387${root}`,
      {
        headers: target.operator,
        params: { ticket_protocol: protocol },
      }
    );
    expect(nativeRows.status()).toBe(200);
    const linkedRow = (await nativeRows.json()).items.find(
      row => row.id === record.id
    );
    expect(linkedRow).toBeTruthy();
    const contextResponse = await parent.request.get(
      `http://127.0.0.1:5387/api/v1/accounts/${account}/jrc_contact_center/call_sessions/${linkedRow.call_session_id}`,
      { headers: target.operator }
    );
    expect(contextResponse.status()).toBe(200);
    const customer = (await contextResponse.json()).item.customer.contacts[0];
    expect(customer.company.id).toBeTruthy();
    const company = page.locator('[data-recording-company-filter]');
    await expect(company).toBeVisible();
    await company.locator('input').fill(customer.company.name);
    const companiesLoaded = page.waitForResponse(response => {
      const url = new URL(response.url());
      return (
        url.pathname === `/api/v1/accounts/${account}/customers/companies` &&
        url.searchParams.get('q') === customer.company.name
      );
    });
    await company.getByRole('button', { name: 'Buscar', exact: true }).click();
    expect((await companiesLoaded).status()).toBe(200);
    await company
      .getByRole('button')
      .filter({ hasText: `${customer.company.name}` })
      .click();
    const field = page.locator('[data-recording-ticket-filter]');
    await expect(field).toBeVisible();
    await field.locator('input').fill(protocol);
    const queried = pending(page, false, protocol);
    await page
      .locator('[data-scoped-recordings] form button[type="submit"]')
      .click();
    const response = await queried;
    expect(response.status()).toBe(200);
    const body = await response.json();
    expect(body.items.map(row => row.id)).toEqual([record.id]);
    expect(body.meta.total).toBe(1);
    await expect(page.locator('[data-recording-row]')).toHaveCount(1);
    const reload = pending(page, false, protocol);
    await page.reload();
    expect((await (await reload).json()).items.map(row => row.id)).toEqual([
      record.id,
    ]);
    await expect(field.locator('input')).toHaveValue(protocol);
    expect(
      new URL(page.url()).searchParams.get('recordings_customer_company_id')
    ).toBe(String(customer.company.id));
    await expect(company).toContainText(customer.company.name);
    expect(
      new URL(page.url()).searchParams.get('recordings_ticket_protocol')
    ).toBe(protocol);
    await expect(page.locator('[data-export-recording-report]')).toHaveCount(0);
    const contrast = await measureLocatorTextContrast(field.locator('span'));
    expect(contrast.ratio).toBeGreaterThanOrEqual(4.5);
    await capture(page, 'native-linked-ticket-reloaded');
    const quality = pending(page, true, protocol);
    await page.locator('[data-recordings-mode="quality"]').click();
    const qualityResponse = await quality;
    expect(qualityResponse.status()).toBe(200);
    expect((await qualityResponse.json()).quality_summary.universe).toBe(1);
    await capture(page, 'same-quality-cohort');
    const cleared = pending(page, true, '');
    await page
      .getByRole('button', { name: 'Limpar filtros', exact: true })
      .click();
    const clearedResponse = await cleared;
    expect(clearedResponse.status()).toBe(200);
    expect((await clearedResponse.json()).quality_summary.universe).toBe(21);
    await expect(field.locator('input')).toHaveValue('');
    expect(
      new URL(page.url()).searchParams.has('recordings_customer_company_id')
    ).toBe(false);
    expect(
      new URL(page.url()).searchParams.has('recordings_ticket_protocol')
    ).toBe(false);
    await capture(page, 'explicit-clear');
    const viewer = await open(target.scoped);
    await expect(viewer.locator('[data-recording-company-filter]')).toHaveCount(
      0
    );
    const deniedCompany = await parent.request.get(
      `http://127.0.0.1:5387${root}`,
      {
        headers: target.scoped,
        params: { customer_company_id: String(customer.company.id) },
      }
    );
    expect(deniedCompany.status()).toBe(401);
    expect(await deniedCompany.json()).not.toHaveProperty('items');
    await expect(viewer.locator('[data-recording-ticket-filter]')).toHaveCount(
      0
    );
    const denied = await parent.request.get(`http://127.0.0.1:5387${root}`, {
      headers: target.scoped,
      params: { ticket_protocol: protocol },
    });
    expect(denied.status()).toBe(401);
    expect(await denied.json()).not.toHaveProperty('items');
    const deniedUI = pending(viewer, false, protocol);
    await viewer.goto(
      `/app/accounts/${account}/contact-center/gravacoes?native_navigation=1&recordings_ticket_protocol=${encodeURIComponent(protocol)}`
    );
    const deniedUIResponse = await deniedUI;
    expect(deniedUIResponse.status()).toBe(401);
    await expect(viewer.locator('[data-recording-row]')).toHaveCount(0);
    await expect(viewer.locator('[data-recording-ticket-filter]')).toHaveCount(
      0
    );
    const recovered = pending(viewer, false, '');
    await viewer
      .getByRole('button', { name: 'Limpar filtros', exact: true })
      .click();
    const recoveredResponse = await recovered;
    expect(recoveredResponse.status()).toBe(200);
    const recoveredPage = await recoveredResponse.json();
    expect(recoveredPage.meta.total).toBe(21);
    await expect(viewer.locator('[data-recording-row]')).toHaveCount(20);
    await capture(viewer, 'independent-Service-Desk-authority');
    expect(errors).toEqual([]);
    expect(prohibited).toEqual([]);
    fs.writeFileSync(
      `.codex/call-center-native-e2e/${info.project.name}-recording-protocol.json`,
      JSON.stringify(
        {
          sha: process.env.GITHUB_SHA,
          project: info.project.name,
          account_id: account,
          synthetic: true,
          actual_dark_theme: dark,
          ticket_id: String(ticketId),
          recording_id: record.id,
          protocol,
          native_filtered_ids: body.items.map(row => row.id),
          current_Cadastro_Mestre_company_id: String(customer.company.id),
          actual_native_company_picker_used: true,
          independent_Cadastro_Mestre_denial_status: deniedCompany.status(),
          company_filter_persisted_after_reload_and_explicitly_cleared: true,
          native_quality_universe: 1,
          actual_UI_reload_and_query_preserved: true,
          explicit_clear_restored_native_universe: 21,
          independent_Service_Desk_denial_status: denied.status(),
          actual_UI_denial_status: deniedUIResponse.status(),
          explicit_denied_filter_recovery_total: recoveredPage.meta.total,
          reports_permission_not_granted: true,
          native_protocol_semantics: 'linked_Service_Desk_Ticket_number',
          contrast,
          screenshots,
          errors,
          prohibited,
          whole_figure_or_Part1_accepted: false,
        },
        null,
        2
      ) + '\n'
    );
  } catch (failure) {
    await preserveNativeChildFailure(info, 'recording-protocol', pages).catch(
      () => null
    );
    throw failure;
  } finally {
    await Promise.all(pages.map(page => page.close()));
  }
}
