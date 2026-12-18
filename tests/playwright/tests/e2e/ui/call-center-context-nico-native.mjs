import { expect } from '@playwright/test';
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import { measureLocatorTextContrast } from './call-center-text-contrast.mjs';
import { isBrowserApiResponse } from './call-center-browser-api.mjs';

// Only the upstream analysis read is substituted by the existing owned Rack fixture.
// Native Rails permissions, current customer identity, SQL and Vue remain real.
export async function verifyNativeContextNico(
  page,
  info,
  target,
  panel,
  originalResponse,
  nativeContext
) {
  const account = String(target.account_id);
  const record = target.recordings.allowed;
  const quality = `/api/v1/accounts/${account}/jrc_contact_center/recordings/${record.id}/quality_review`;
  const details = page.getByRole('dialog').last();
  const root = 'http://127.0.0.1:5387';
  const writes = [];
  const onRequest = request => {
    if (!['GET', 'HEAD'].includes(request.method()))
      writes.push({
        method: request.method(),
        path: new URL(request.url()).pathname,
      });
  };
  const pending = path =>
    page.waitForResponse(response =>
      isBrowserApiResponse(
        response,
        page.url(),
        new URL(path, root).href,
        'GET'
      )
    );
  const assertIdentity = body => {
    expect(String(body.account_id)).toBe(account);
    expect(String(body.recording_id)).toBe(String(record.id));
  };
  const control = mode => {
    const raw = execFileSync(
      'bundle',
      [
        'exec',
        'rails',
        'runner',
        'script/jrc_call_center_quality_read_state.rb',
        account,
        String(record.id),
        mode,
      ],
      {
        cwd: process.env.GITHUB_WORKSPACE,
        env: process.env,
        encoding: 'utf8',
        timeout: 45000,
        maxBuffer: 512 * 1024,
      }
    );
    const result = JSON.parse(raw.trim().split('\n').at(-1));
    expect(result).toMatchObject({
      source_sha: process.env.GITHUB_SHA,
      account_id: account,
      recording_id: String(record.id),
      mode,
    });
    return result;
  };
  const capture = async label => {
    expect(
      await page.evaluate(
        () => document.documentElement.scrollWidth <= innerWidth
      )
    ).toBe(true);
    expect(
      await page.evaluate(() =>
        document.documentElement.classList.contains('dark')
      )
    ).toBe(info.project.name.endsWith('dark'));
    const file = `.codex/call-center-native-e2e/${info.project.name}-context-nico-${label}.png`;
    await page.screenshot({ path: file, fullPage: true });
    return file;
  };
  expect(nativeContext.item.queue).not.toHaveProperty('updated_at');
  expect(nativeContext.item.attendant).not.toHaveProperty('updated_at');
  await expect(
    panel.locator('[data-recording-context-call-source]')
  ).toContainText(
    'Esta consulta não informa a data de atualização nem o estado cadastral dessas duas fontes'
  );
  await expect(
    panel.locator(
      '[data-recording-context-nico] [data-original-review-scope-note]'
    )
  ).toHaveCount(0);
  const summary = panel.locator('[data-context-native-analysis-summary]');
  const themes = panel.locator('[data-context-native-analysis-themes]');
  assertIdentity(originalResponse);
  await expect(summary).toHaveText(originalResponse.original.resumo_conversa);
  await expect(themes.locator('li')).toHaveText(
    originalResponse.original.themes
  );
  await expect(summary.locator('img, script')).toHaveCount(0);
  const missingFactors = panel.locator('[data-context-factors-not-reported]');
  await expect(missingFactors).toContainText(
    'A análise original não informou fatores contextuais'
  );
  await expect(
    panel.locator(
      '[data-recording-context-nico] input, [data-recording-context-nico] form'
    )
  ).toHaveCount(0);
  await summary.scrollIntoViewIfNeeded();
  const summaryContrast = await measureLocatorTextContrast(summary);
  expect(summaryContrast.ratio).toBeGreaterThanOrEqual(4.5);
  const screenshots = [await capture('original-summary')];
  let configured = false;
  let baseline;
  let restored;
  let originalFailure;
  let outage;
  let retry;
  let errorContrast;
  const factorStates = [];
  page.on('request', onRequest);
  try {
    for (const [mode, expectedState] of [
      ['factors_reported', 'reported'],
      ['factors_empty', 'empty'],
      ['factors_invalid', 'unavailable'],
    ]) {
      configured = true;
      const state = control(mode);
      await details.locator('[data-recording-quality-history-open]').click();
      const qualityRead = pending(quality);
      await details.locator('[data-recording-context-open]').click();
      const result = await qualityRead;
      expect(result.status()).toBe(200);
      const body = await result.json();
      assertIdentity(body);
      const factors = body.original.sentiment_factors;
      expect(factors.schema_version).toBe(1);
      expect(factors.state).toBe(
        expectedState === 'empty' ? 'reported' : expectedState
      );
      const card = panel.locator('[data-recording-sentiment-factors]');
      await expect(card).toHaveAttribute('data-factor-state', expectedState);
      await expect(summary).toHaveText(
        originalResponse.original.resumo_conversa
      );
      await expect(panel.locator('[data-open-linked-master]')).toBeEnabled();
      await expect(panel.locator('[data-open-linked-history]')).toBeEnabled();
      if (expectedState === 'reported') {
        expect(factors.items).toHaveLength(1);
        expect(factors.items[0]).not.toHaveProperty('evidence');
        await expect(card.locator('[data-native-factor-text]')).toHaveText(
          factors.items.map(row => row.text)
        );
        await expect(card.locator('[data-native-factor-impact]')).toHaveText(
          'Impacto positivo estimado'
        );
        const contrast = await measureLocatorTextContrast(
          card.locator('[data-native-factor-text]').first()
        );
        expect(contrast.ratio).toBeGreaterThanOrEqual(4.5);
        factorStates.push({ mode, state, body, factor_contrast: contrast });
      } else {
        await expect(card.locator('[data-native-factor-text]')).toHaveCount(0);
        factorStates.push({ mode, state, body });
      }
      await card.scrollIntoViewIfNeeded();
      screenshots.push(await capture('factors-' + expectedState));
    }
    configured = true;
    baseline = control('unavailable');
    await details.locator('[data-recording-quality-history-open]').click();
    const callPath = `/api/v1/accounts/${account}/jrc_contact_center/call_sessions/${nativeContext.item.id}`;
    const nativeCall = pending(callPath);
    const unavailable = pending(quality);
    await details.locator('[data-recording-context-open]').click();
    const [contextResponse, failed] = await Promise.all([
      nativeCall,
      unavailable,
    ]);
    expect(contextResponse.status()).toBe(200);
    const call = await contextResponse.json();
    expect(String(call.account_id)).toBe(account);
    expect(call.item.external_session_id).toBe(record.call_id);
    outage = await failed.json();
    expect(failed.status()).toBe(503);
    expect(outage.error).toBe('quality_analysis_source_unavailable');
    expect(outage).not.toHaveProperty('original');
    const alert = panel.locator(
      '[data-recording-context-nico] [data-analysis-state]'
    );
    await expect(alert).toHaveAttribute(
      'data-analysis-state',
      'SOURCE_UNAVAILABLE'
    );
    await expect(alert).toHaveAttribute('role', 'alert');
    await expect(summary).toHaveCount(0);
    await expect(themes).toHaveCount(0);
    await expect(panel.locator('[data-recording-context-contact]')).toHaveText(
      call.item.customer.contacts[0].name
    );
    await expect(panel.locator('[data-open-linked-master]')).toBeEnabled();
    await expect(panel.locator('[data-open-linked-history]')).toBeEnabled();
    await alert.scrollIntoViewIfNeeded();
    errorContrast = await measureLocatorTextContrast(alert);
    expect(errorContrast.ratio).toBeGreaterThanOrEqual(4.5);
    screenshots.push(await capture('source-unavailable-core-preserved'));
    const nativeContact = await panel
      .locator('[data-recording-context-contact]')
      .elementHandle();
    restored = control('available');
    configured = false;
    expect(restored.review_count).toBe(baseline.review_count);
    const recovered = pending(quality);
    await panel
      .locator('[data-recording-context-nico] [data-recording-analysis-retry]')
      .click();
    const recoveredResponse = await recovered;
    expect(recoveredResponse.status()).toBe(200);
    retry = await recoveredResponse.json();
    assertIdentity(retry);
    await expect(summary).toHaveText(originalResponse.original.resumo_conversa);
    await expect(
      panel.locator('[data-recording-context-nico] [data-analysis-state]')
    ).toHaveCount(0);
    expect(await nativeContact.evaluate(element => element.isConnected)).toBe(
      true
    );
    screenshots.push(await capture('native-retry-original-restored'));
  } catch (error) {
    originalFailure = error;
  }
  if (configured) {
    try {
      restored = control('available');
      expect(restored.review_count).toBe(baseline.review_count);
    } catch (error) {
      originalFailure ??= error;
    }
  }
  page.off('request', onRequest);
  if (originalFailure) throw originalFailure;
  expect(writes).toEqual([]);
  fs.writeFileSync(
    `.codex/call-center-native-e2e/${info.project.name}-context-nico-native.json`,
    JSON.stringify(
      {
        sha: process.env.GITHUB_SHA,
        project: info.project.name,
        account_id: account,
        recording_id: String(record.id),
        synthetic: true,
        original_response: originalResponse,
        original_summary_and_themes_from_exact_authorized_read: true,
        no_causal_factor_inference: true,
        native_Rails_and_SQL: true,
        upstream_provider_read_substituted: true,
        no_external_homologation: true,
        native_customer_preserved_during_source_outage: true,
        native_customer_not_remounted_on_Nico_retry: true,
        factor_states: factorStates,
        explicit_empty_distinct_from_absence: true,
        invalid_factors_do_not_hide_native_customer: true,
        outage,
        retry,
        no_browser_mutations: writes.length === 0,
        review_count_before: baseline.review_count,
        review_count_after: restored.review_count,
        summary_contrast: summaryContrast,
        error_contrast: errorContrast,
        screenshots,
        whole_figure21_accepted: false,
      },
      null,
      2
    )
  );
}
