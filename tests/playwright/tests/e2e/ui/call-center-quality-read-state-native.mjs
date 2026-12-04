import { expect } from '@playwright/test';
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import { measureLocatorTextContrast } from './call-center-text-contrast.mjs';

// Only upstream Nico availability is simulated. HTTP, current authority, SQL,
// Vue, actual CSS and preservation of human revisions remain native.
export async function verifyNativeQualityReadStates(
  page,
  info,
  target,
  details
) {
  const account = String(target.account_id);
  const record = target.recordings.allowed;
  const root = `/api/v1/accounts/${account}/jrc_contact_center/recordings`;
  const quality = `${root}/${record.id}/quality_review`;
  const transcript = `${quality}/transcript`;
  const screenshots = [];
  const observations = [];
  const writes = [];
  let originalFailure;
  let configured = false;
  let baseline;
  let restored;
  const onRequest = request => {
    if (!['GET', 'HEAD'].includes(request.method()))
      writes.push({
        method: request.method(),
        path: new URL(request.url()).pathname,
      });
  };
  page.on('request', onRequest);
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
        timeout: 45000,
        maxBuffer: 512 * 1024,
        encoding: 'utf8',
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
  const responseTo = async (path, action, status, code) => {
    const pending = page.waitForResponse(
      response =>
        response.request().method() === 'GET' &&
        new URL(response.url()).pathname === path
    );
    await action();
    const response = await pending;
    expect(response.status()).toBe(status);
    const body = await response.json();
    expect(body).toMatchObject({ error: code });
    expect(body).not.toHaveProperty('original');
    return body;
  };
  const capture = async (mode, surface, message) => {
    await expect(message).toBeVisible();
    await expect(message).not.toContainText('JRC_CONTACT_CENTER');
    if (mode === 'absent')
      await expect(message).toHaveText(
        'A fonte ainda não disponibiliza análise para esta chamada. Você pode atualizar a consulta.'
      );
    await message.scrollIntoViewIfNeeded();
    const contrast = await measureLocatorTextContrast(message);
    await info.attach(`quality-${mode}-${surface}-contrast`, {
      body: JSON.stringify(contrast),
      contentType: 'application/json',
    });
    expect(contrast.ratio).toBeGreaterThanOrEqual(4.5);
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
    const path = `.codex/call-center-native-e2e/${info.project.name}-quality-source-${mode}-${surface}.png`;
    await page.screenshot({ path, fullPage: true });
    screenshots.push(path);
    return contrast;
  };
  try {
    for (const mode of [
      'absent',
      'unavailable',
      'processando',
      'erro',
      'concluido',
    ]) {
      const fixture = control(mode);
      configured = true;
      baseline ??= fixture.review_count;
      expect(fixture.review_count).toBe(baseline);
      const unavailable = mode === 'unavailable';
      const status = unavailable ? 503 : 422;
      const code = unavailable
        ? 'quality_analysis_source_unavailable'
        : 'quality_analysis_not_available';
      const state = unavailable ? 'SOURCE_UNAVAILABLE' : 'NO_ANALYSIS';
      const role = unavailable ? 'alert' : 'status';
      const summary = await page.request.get(
        `http://127.0.0.1:5387${root}/quality_report`,
        {
          headers: target.operator,
          params: { q: record.call_id },
        }
      );
      const aggregate = await summary.json();
      if (!unavailable) {
        expect(summary.status()).toBe(200);
        expect(aggregate.quality_summary).toMatchObject({
          universe: 1,
          analyzed: 0,
          without_analysis: 1,
          counts: { positivo: 0, neutro: 0, negativo: 0 },
          percentages: { positivo: null, neutro: null, negativo: null },
        });
      } else {
        expect(summary.status()).toBe(503);
        expect(aggregate.error).toBe('quality_summary_source_unavailable');
        expect(aggregate).not.toHaveProperty('quality_summary');
      }
      await responseTo(
        transcript,
        () => details.locator('[data-recording-transcript-open]').click(),
        status,
        code
      );
      const transcriptState = details.locator('[data-analysis-state]');
      await expect(transcriptState).toHaveAttribute(
        'data-analysis-state',
        unavailable ? 'UNAVAILABLE' : 'NO_ANALYSIS'
      );
      await expect(transcriptState).toHaveAttribute('role', role);
      await expect(details.locator('[data-transcript-text]')).toHaveCount(0);
      const transcriptContrast = await capture(
        mode,
        'transcript',
        transcriptState
      );
      await responseTo(
        quality,
        () => details.locator('[data-recording-quality-open]').click(),
        status,
        code
      );
      const review = page.locator('[data-quality-review]');
      const reviewState = review.locator('[data-analysis-state]');
      await expect(reviewState).toHaveAttribute('data-analysis-state', state);
      await expect(reviewState).toHaveAttribute('role', role);
      await expect(review.locator('[data-quality-original-score]')).toHaveCount(
        0
      );
      await expect(review.locator('[data-quality-save]')).toHaveCount(0);
      const reviewContrast = await capture(mode, 'review', reviewState);
      await review
        .getByRole('button', { name: 'Cancelar', exact: true })
        .click();
      await expect(review).toHaveCount(0);
      const processingResponse = await responseTo(
        quality,
        () => details.locator('[data-recording-analysis-open]').click(),
        status,
        code
      );
      const analysis = details.locator('[data-recording-original-analysis]');
      const analysisState = analysis.locator('[data-analysis-state]');
      await expect(analysisState).toHaveAttribute('data-analysis-state', state);
      await expect(analysisState).toHaveAttribute('role', role);
      await expect(
        analysis.locator('[data-analysis-original-score]')
      ).toHaveCount(0);
      const analysisContrast = await capture(mode, 'analysis', analysisState);
      let processingObservation = null;
      const processing = analysis.locator('[data-analysis-processing-state]');
      if (!unavailable) {
        const expectedState = mode === 'absent' ? 'not_reported' : mode;
        expect(processingResponse).toMatchObject({
          account_id: account,
          recording_id: String(record.id),
          processing_state: expectedState,
        });
        await expect(processing).toHaveAttribute(
          'data-analysis-processing-state',
          expectedState
        );
        const processingRole = mode === 'erro' ? 'alert' : 'status';
        await expect(processing).toHaveAttribute('role', processingRole);
        const processingContrast =
          mode === 'absent'
            ? await measureLocatorTextContrast(processing)
            : await capture(mode, 'processing-state', processing);
        expect(processingContrast.ratio).toBeGreaterThanOrEqual(4.5);
        processingObservation = {
          actual_api_state: processingResponse.processing_state,
          actual_recording_id: processingResponse.recording_id,
          actual_account_id: processingResponse.account_id,
          native_UI_state: expectedState,
          role: processingRole,
          contrast: processingContrast,
        };
      } else await expect(processing).toHaveCount(0);
      observations.push({
        mode,
        native_status: status,
        native_error: code,
        summary_status: summary.status(),
        summary_without_analysis: unavailable
          ? null
          : aggregate.quality_summary.without_analysis,
        aggregate_never_invents_zero_during_outage:
          mode === 'unavailable' ? !('quality_summary' in aggregate) : true,
        role,
        contrast: [transcriptContrast, reviewContrast, analysisContrast],
        processing_observation: processingObservation,
      });
    }
  } catch (error) {
    originalFailure = error;
    await page
      .screenshot({
        path: `.codex/call-center-native-e2e/${info.project.name}-quality-source-failure.png`,
        fullPage: true,
        timeout: 5000,
      })
      .catch(() => null);
  }
  if (configured) {
    try {
      restored = control('available');
      expect(restored.review_count).toBe(baseline);
    } catch (error) {
      if (!originalFailure) originalFailure = error;
      await info.attach('owned-source-restoration-failed', {
        body: 'Owned read state restoration failed; no retry.',
        contentType: 'text/plain',
      });
    }
  }
  if (originalFailure) {
    page.off('request', onRequest);
    throw originalFailure;
  }
  try {
    const pending = page.waitForResponse(
      response =>
        response.request().method() === 'GET' &&
        new URL(response.url()).pathname === quality
    );
    await details.locator('[data-recording-analysis-retry]').click();
    const recovered = await pending;
    expect(recovered.status()).toBe(200);
    const body = await recovered.json();
    expect(String(body.account_id)).toBe(account);
    expect(String(body.recording_id)).toBe(String(record.id));
    expect(body.original.nota_final).toBe(0);
    await expect(details.locator('[data-analysis-original-score]')).toHaveText(
      '0'
    );
    await expect(details.locator('[data-analysis-state]')).toHaveCount(0);
    await expect(
      details.locator('[data-analysis-processing-state]')
    ).toHaveCount(0);
    expect(writes).toEqual([]);
    fs.writeFileSync(
      `.codex/call-center-native-e2e/${info.project.name}-quality-read-states.json`,
      JSON.stringify(
        {
          sha: process.env.GITHUB_SHA,
          project: info.project.name,
          account_id: account,
          recording_id: String(record.id),
          synthetic: true,
          upstream_source_simulated: true,
          actual_dark_theme: await page.evaluate(() =>
            document.documentElement.classList.contains('dark')
          ),
          native_HTTP_and_SQL_real: true,
          observations,
          writes,
          screenshots,
          review_count_before: baseline,
          review_count_after: restored.review_count,
          source_state_restored: restored.mode === 'available',
          explicit_native_retry_recovered_status: recovered.status(),
          restored_original_score: body.original.nota_final,
          no_queue_or_processing_state_invented: true,
          external_Nico_homologated: false,
          whole_figure_accepted: false,
        },
        null,
        2
      )
    );
  } finally {
    page.off('request', onRequest);
  }
}
