import { expect } from '@playwright/test';
import fs from 'node:fs';
import { measureTextContrast } from './call-center-text-contrast.mjs';
import { bindBrowserApiResponse, isEndingRuleListResponse } from './call-center-browser-api.mjs';

export async function verifyEndingNico(parent, info, target, foreignHeaders) {
  const page = await parent.context().newPage();
  const dark = info.project.name.endsWith('dark');
  const root = '/api/v1/accounts/' + target.account_id + '/jrc_contact_center';
  const endpoint = root + '/acw_policy/ending_rules';
  const observed = bindBrowserApiResponse(page, 'http://127.0.0.1:5387');
  const name = 'SYNTHETIC native inactive Nico browser';
  const code = 'SYNTHETIC_BROWSER_NICO_DRAFT';
  const errors = [];
  const forbidden = [];
  const screenshots = [];
  const listResponses = [];
  page.on('response', response => {
    const url = new URL(response.url());
    if (url.pathname !== endpoint || response.request().method() !== 'GET') return;
    listResponses.push({ path: url.pathname, query: Object.fromEntries(url.searchParams), status: response.status() });
    if (listResponses.length > 8) listResponses.shift();
  });
  let stage = 'open';
  page.on('pageerror', error => errors.push(error.message));
  await page.route('**/*', route => {
    const request = route.request();
    const url = new URL(request.url());
    const outside = ['http:', 'https:'].includes(url.protocol) &&
      !['http://127.0.0.1:5386', 'http://127.0.0.1:5387'].includes(url.origin);
    const command = !['GET', 'HEAD'].includes(request.method()) &&
      /\/(commands|sync_calls|telephony_integration|analyze|ending_destinations|tasks)(?:[/?]|$)/.test(url.pathname);
    if (outside || command) {
      forbidden.push(url.origin + url.pathname);
      return route.abort('blockedbyclient');
    }
    return route.continue();
  });
  await page.addInitScript(({ auth, isDark }) => {
    window.__SYNTHETIC_AUTH__ = auth;
    document.addEventListener('DOMContentLoaded', () =>
      document.documentElement.classList.toggle('dark', isDark));
  }, { auth: target.administrator, isDark: dark });
  const openEditor = async () => {
    await page.locator('[data-manage-ending-reasons]').click();
    const loaded = page.waitForResponse(response => isEndingRuleListResponse(response, page.url(), target.account_id));
    await page.locator('[data-ending-automations-open]').click();
    const response = await loaded;
    expect(response.status()).toBe(200);
    const body = await response.json();
    expect(String(body.account_id)).toBe(String(target.account_id));
    expect(body.editor_context.destination_options.nico).toEqual({
      reference_available: true, configuration_available: false,
    });
    await expect(page.locator('[data-ending-automation-editor]')).toBeVisible();
  };
  try {
    await page.goto('/app/accounts/' + target.account_id + '/contact-center/control-desk/closures');
    expect(await page.evaluate(() => document.documentElement.classList.contains('dark'))).toBe(dark);
    await openEditor();
    const editor = page.locator('[data-ending-automation-editor]');
    await editor.locator('[data-ending-rule-new]').click();
    await editor.locator('[data-ending-rule-code]').fill(code);
    await editor.locator('[data-ending-rule-name]').fill(name);
    await editor.locator('[data-ending-rule-reason]').selectOption(target.automation_reason);
    await editor.locator('[data-ending-rule-timing]').selectOption('call_end');
    await editor.locator('[data-ending-execution-mode]').selectOption('agent_confirmation');
    await editor.locator('[data-acw-rule-target] select').selectOption(String(target.queue_id));
    await expect(editor.locator('[data-ending-rule-active]')).not.toBeChecked();
    await editor.locator('[data-ending-configure-destination="nico"]').click();
    const nico = page.locator('[data-ending-nico-configuration]');
    await expect(nico).toBeVisible();
    await expect(nico.locator('[role="alert"]')).toBeVisible();
    await expect(nico.locator('[data-ending-nico-reviewed]')).toBeEnabled();
    await expect(nico.locator('[data-ending-nico-apply]')).toBeDisabled();
    await nico.locator('[data-ending-nico-reviewed]').check();
    const [contrast] = await nico.locator('h4').evaluate(measureTextContrast);
    expect(contrast.ratio).toBeGreaterThanOrEqual(4.5);
    const image = '.codex/call-center-native-e2e/' + info.project.name + '-ending-nico-reviewed.png';
    await page.screenshot({ path: image, fullPage: true });
    screenshots.push(image);
    expect(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).toBe(true);
    await nico.locator('[data-ending-nico-apply]').click();
    await expect(editor.locator('[data-ending-rule-preview]')).toContainText('"kind": "nico"');
    await editor.locator('[data-ending-rule-reviewed]').check();
    stage = 'persist';
    const saved = page.waitForResponse(response => observed(response, endpoint, 'POST'));
    await editor.locator('[data-ending-rule-save]').click();
    const accepted = await saved;
    expect(accepted.status()).toBe(200);
    expect((await accepted.json()).item).toMatchObject({
      code, active: false, destination_schema_version: 3,
      actions: [{ kind: 'nico', parameters: {} }],
    });
    await expect(editor.locator('[data-ending-rule-saved]')).toBeVisible();
    stage = 'reload';
    await page.reload();
    await openEditor();
    const entry = page.locator('[data-ending-rule-entry]').filter({ hasText: name });
    await expect(entry).toHaveCount(1);
    await expect(entry.locator('[data-ending-rule-summary-destination="nico"]')).toBeVisible();
    await entry.locator('[data-ending-rule-edit]').click();
    await expect(editor.locator('[data-ending-rule-active]')).not.toBeChecked();
    await editor.locator('[data-ending-configure-destination="nico"]').click();
    await expect(nico.locator('[data-ending-nico-reviewed]')).not.toBeChecked();
    await expect(nico.locator('[data-ending-nico-apply]')).toBeDisabled();
    await nico.locator('[data-ending-nico-cancel]').click();
    await editor.locator('[data-ending-rule-active]').check();
    await expect(editor.locator('[data-ending-rule-save]')).toBeDisabled();
    await editor.locator('[data-ending-configure-destination="nico"]').click();
    await expect(nico.locator('[data-ending-nico-reviewed]')).toBeDisabled();
    await expect(nico.locator('[data-ending-nico-apply]')).toBeDisabled();
    const reloadImage = '.codex/call-center-native-e2e/' + info.project.name + '-ending-nico-active-blocked.png';
    await page.screenshot({ path: reloadImage, fullPage: true });
    screenshots.push(reloadImage);
    expect(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).toBe(true);
    const foreign = await page.request.get('http://127.0.0.1:5387' + endpoint, { headers: foreignHeaders });
    expect([401, 403, 404]).toContain(foreign.status());
    expect(await foreign.text()).not.toContain(name);
    expect(errors).toEqual([]);
    expect(forbidden).toEqual([]);
    fs.writeFileSync('.codex/call-center-native-e2e/' + info.project.name + '-ending-nico-native.json',
      JSON.stringify({ sha: process.env.GITHUB_SHA, synthetic: true, project: info.project.name,
        account_id: String(target.account_id), persisted_schema: 3, active: false,
        inactive_draft_saved_and_reloaded: true, fresh_review_on_reopen: true,
        active_unconfigured_provider_blocked: true, foreign_status: foreign.status(),
        actual_dark_theme: dark, horizontal_overflow_absent: true, contrast,
        effects_executed: false, configuration_only: true, screenshots, errors, forbidden }));
  } catch (error) {
    const failure = '.codex/call-center-native-e2e/' + info.project.name + '-ending-nico-failure.png';
    await page.screenshot({ path: failure, fullPage: true }).catch(() => {});
    fs.writeFileSync('.codex/call-center-native-e2e/' + info.project.name + '-ending-nico-failure.json',
      JSON.stringify({ sha: process.env.GITHUB_SHA, synthetic: true, stage, errors, forbidden, listResponses, screenshot: failure }));
    throw error;
  } finally {
    await page.close();
  }
}
