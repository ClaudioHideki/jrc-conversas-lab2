import { openNativeRecordingList } from './call-center-native-recording-navigation.mjs';
import { expect } from '@playwright/test';
import fs from 'node:fs';
import { createHash } from 'node:crypto';
import { isNativePlaybackAudit } from './call-center-native-playback-audit.mjs';
import {
  observeNativeChild,
  preserveNativeChildFailure,
} from './call-center-native-child-failure.mjs';
import { measureLocatorTextContrast } from './call-center-text-contrast.mjs';

// Native API, current scopes, DOM and HTMLAudioElement. Explicit timings are
// supplied only for the separate owned WAV fixture; this is not a Nico acceptance.
export async function verifyNativeTimedTranscript(parent, info, target) {
  const page = await parent.context().newPage();
  observeNativeChild(page);
  const account = String(target.account_id);
  const recording = target.timed_transcript_record;
  const base = `/api/v1/accounts/${account}/jrc_contact_center/recordings`;
  const transcriptPath = `${base}/${recording.id}/quality_review/transcript`;
  const errors = [];
  const prohibited = [];
  const requests = [];
  const dark = info.project.name.endsWith('dark');
  const screenshots = [];
  page.on('pageerror', error => errors.push(error.message));
  page.on('request', request => {
    if (new URL(request.url()).pathname === transcriptPath)
      requests.push(request.method());
  });
  await page.route('**/*', route => {
    const request = route.request();
    const url = new URL(request.url());
    const owned = ['http://127.0.0.1:5386', 'http://127.0.0.1:5387'].includes(
      url.origin
    );
    if (
      ['http:', 'https:'].includes(url.protocol) &&
      (!owned ||
        (!['GET', 'HEAD'].includes(request.method()) &&
          !isNativePlaybackAudit(
            url,
            request.method(),
            account,
            String(recording.id)
          )))
    ) {
      prohibited.push(`${request.method()} ${url.origin}${url.pathname}`);
      return route.abort('blockedbyclient');
    }
    return route.continue();
  });
  await page.addInitScript(
    ({ auth, isDark }) => {
      Reflect.set(window, '__SYNTHETIC_AUTH__', auth);
      document.addEventListener('DOMContentLoaded', () =>
        document.documentElement.classList.toggle('dark', isDark)
      );
    },
    { auth: target.scoped, isDark: dark }
  );
  const capture = async suffix => {
    expect(
      await page.evaluate(
        () => document.documentElement.scrollWidth <= innerWidth
      )
    ).toBe(true);
    expect(
      await page
        .locator('html')
        .evaluate(node => node.classList.contains('dark'))
    ).toBe(dark);
    const file = `.codex/call-center-native-e2e/${info.project.name}-timed-transcript-${suffix}.png`;
    await page.screenshot({ path: file });
    screenshots.push(file);
  };
  try {
    await openNativeRecordingList(page, {
      url: `/app/accounts/${account}/contact-center/gravacoes?native_navigation=1&recordings_q=${encodeURIComponent(recording.call_id)}`,
      accountId: account,
      total: 1,
      rows: 1,
    });
    await page.locator(`[data-recording-details="${recording.id}"]`).click();
    const opened = page.waitForResponse(
      response => new URL(response.url()).pathname === transcriptPath
    );
    await page.locator('[data-recording-transcript-open]').click();
    const first = await opened;
    expect(first.status()).toBe(200);
    const source = await first.json();
    expect(source).toMatchObject({
      account_id: account,
      recording_id: recording.id,
      call_id: recording.call_id,
      temporal_alignment: 'native_source_timestamps',
      duration_seconds: 90,
      timing_schema_version: 1,
    });
    expect(source.segments.map(row => row.start)).toEqual([0, 85]);
    expect(source.audio_sha256).toMatch(/^[a-f0-9]{64}$/);
    expect(source.segment_sentiment_status).toBe('provided');
    expect(source.segment_sentiments).toEqual([
      { segment_id: '0', sentiment: 'negativo', confidence: 'media' },
      { segment_id: '1', sentiment: 'critico', confidence: 'baixa' },
    ]);
    expect(source.segment_sentiment_source).toMatchObject({
      schema_version: 1,
      origin: 'analysis_of_transcript_segments',
      call_id: recording.call_id,
      audio_sha256: source.audio_sha256,
      model: 'synthetic-segment-response-model',
    });
    const segments = page.locator('[data-transcript-segment]');
    await expect(segments).toHaveCount(2);
    await expect(segments.first()).toBeDisabled();
    await expect(segments.last()).toBeDisabled();
    const timeline = page.locator('[data-transcript-timeline]');
    const points = timeline.locator('[data-transcript-timeline-point]');
    await expect(points).toHaveCount(2);
    await expect(points.last()).toHaveAttribute('aria-disabled', 'true');
    await expect(
      timeline.locator('[data-transcript-timeline-limit]')
    ).toContainText('sentimento estimado do texto');
    await expect(points.first()).toHaveAttribute(
      'data-segment-sentiment',
      'negativo'
    );
    await expect(points.last()).toHaveAttribute(
      'data-segment-sentiment',
      'critico'
    );
    await expect(points.last()).toHaveAttribute(
      'data-segment-confidence',
      'baixa'
    );
    await expect(segments.last().locator('[data-segment-estimate]')).toHaveText(
      'Sentimento estimado: crítico · Confiança qualitativa: baixa'
    );
    await expect(page.locator('[data-transcript-audio-binding]')).toBeVisible();
    await capture('unbound');
    const mediaResponse = page.waitForResponse(
      response =>
        new URL(response.url()).pathname === `${base}/${recording.id}/playback`
    );
    await page.locator('[data-recording-listen]').click();
    const loaded = await mediaResponse;
    expect(loaded.status()).toBe(200);
    const audioSha256 = createHash('sha256')
      .update(await loaded.body())
      .digest('hex');
    expect(audioSha256).toBe(source.audio_sha256);
    expect(loaded.headers()['x-jrc-recording-content-sha256']).toBe(
      audioSha256
    );
    const audio = page.locator('[data-recording-selected] audio');
    await expect.poll(() => audio.evaluate(node => node.duration)).toBe(90);
    await expect(segments.last()).toBeEnabled();
    await segments.last().click();
    await expect
      .poll(() => audio.evaluate(node => node.currentTime))
      .toBeCloseTo(85, 1);
    expect(await audio.evaluate(node => node.paused)).toBe(true);
    await expect(page.locator('[data-native-recording-seek]')).toHaveValue(
      '85'
    );
    const position = await audio.evaluate(node => ({
      seconds: node.currentTime,
      duration: node.duration,
      paused: node.paused,
    }));
    const progress = Number(
      await page.locator('[data-native-recording-seek]').inputValue()
    );
    await expect(segments.last()).toContainText('01:25');
    await expect(segments.last()).toHaveAttribute('aria-current', 'true');
    await expect(page.locator('[data-transcript-audio-binding]')).toHaveCount(
      0
    );
    const contrast = await measureLocatorTextContrast(
      segments.last().locator('span.whitespace-pre-wrap')
    );
    expect(contrast.ratio).toBeGreaterThanOrEqual(4.5);
    await capture('bound-position');
    const transcriptReads = requests.length;
    await points.first().click();
    await expect.poll(() => audio.evaluate(node => node.currentTime)).toBe(0);
    await expect(segments.first()).toHaveAttribute('aria-current', 'true');
    await points.last().focus();
    await points.last().press('Enter');
    await expect
      .poll(() => audio.evaluate(node => node.currentTime))
      .toBeCloseTo(85, 1);
    await expect(points.last()).toHaveAttribute('aria-pressed', 'true');
    await expect(segments.last()).toHaveAttribute('aria-current', 'true');
    expect(await audio.evaluate(node => node.paused)).toBe(true);
    expect(requests).toHaveLength(transcriptReads);
    await capture('timeline-point-position');
    // Exercise real native controls, not merely their labels or Vue mocks.
    const player = page.locator('[data-recording-selected]');
    await player.getByRole('button', { name: '1x', exact: true }).click();
    const playbackRate = await audio.evaluate(node => node.playbackRate);
    expect(playbackRate).toBe(1.5);
    const volumeControl = player.locator('[data-native-recording-volume]');
    await volumeControl.focus();
    await volumeControl.press('Home');
    for (let index = 0; index < 8; index += 1) {
      await volumeControl.press('ArrowRight');
    }
    await expect
      .poll(() => audio.evaluate(node => node.volume))
      .toBeCloseTo(0.4, 4);
    const actualVolume = await audio.evaluate(node => node.volume);
    await points.first().click();
    await expect.poll(() => audio.evaluate(node => node.currentTime)).toBe(0);
    const skippedSeconds = [];
    for (const [control, expectedSeconds] of [
      ['[data-native-recording-forward]', 15],
      ['[data-native-recording-rewind]', 0],
      ['[data-native-recording-rewind]', 0],
    ]) {
      await player.locator(control).click();
      await expect
        .poll(() => audio.evaluate(node => node.currentTime))
        .toBe(expectedSeconds);
      expect(await audio.evaluate(node => node.paused)).toBe(true);
      skippedSeconds.push(await audio.evaluate(node => node.currentTime));
    }
    await points.last().click();
    await player.locator('[data-native-recording-forward]').click();
    await expect.poll(() => audio.evaluate(node => node.currentTime)).toBe(90);
    expect(await audio.evaluate(node => node.paused)).toBe(true);
    skippedSeconds.push(await audio.evaluate(node => node.currentTime));
    await points.first().click();
    await expect.poll(() => audio.evaluate(node => node.currentTime)).toBe(0);
    const reproduction = page.waitForResponse(response =>
      isNativePlaybackAudit(
        new URL(response.url()),
        response.request().method(),
        account,
        String(recording.id)
      )
    );
    await player.locator('[data-native-recording-play]').click();
    const audited = await reproduction;
    expect(audited.status()).toBe(200);
    const audit = await audited.json();
    expect(audit).toMatchObject({
      account_id: account,
      recording_id: recording.id,
      logged: true,
    });
    expect(audit.request_id).toBe(audited.request().postDataJSON().request_id);
    await expect.poll(() => audio.evaluate(node => node.paused)).toBe(false);
    await expect
      .poll(() => audio.evaluate(node => node.currentTime))
      .toBeGreaterThan(0.05);
    await player.locator('[data-native-recording-play]').click();
    await expect.poll(() => audio.evaluate(node => node.paused)).toBe(true);
    const nativeControls = {
      skip_seconds: 15,
      skipped_positions: skippedSeconds,
      skip_preserved_paused_state: true,
      playback_rate: playbackRate,
      volume: actualVolume,
      played_seconds: await audio.evaluate(node => node.currentTime),
      paused_after_click: await audio.evaluate(node => node.paused),
      native_audit_request_id: audit.request_id,
      native_audit_logged: audit.logged,
      native_audit_status: audited.status(),
    };
    expect(nativeControls.played_seconds).toBeGreaterThan(0.05);
    expect(nativeControls.played_seconds).toBeLessThan(90);
    await player.getByRole('button', { name: '1.5x', exact: true }).click();
    await player.getByRole('button', { name: '2x', exact: true }).click();
    await expect.poll(() => audio.evaluate(node => node.playbackRate)).toBe(1);
    await volumeControl.focus();
    await volumeControl.press('End');
    await expect.poll(() => audio.evaluate(node => node.volume)).toBe(1);
    await points.last().click();
    await expect
      .poll(() => audio.evaluate(node => node.currentTime))
      .toBeCloseTo(85, 1);
    expect(await audio.evaluate(node => node.paused)).toBe(true);
    await page.locator('[data-transcript-search]').fill('never changed');
    await expect(segments).toHaveCount(1);
    await expect(segments).toContainText('transcript never changed');
    expect(requests).toEqual(['GET']);
    // A native reload withdraws the old Blob. The same source must bind again.
    await openNativeRecordingList(page, {
      url: page.url(),
      accountId: account,
      total: 1,
      rows: 1,
      reload: true,
    });
    await page.locator(`[data-recording-details="${recording.id}"]`).click();
    const reread = page.waitForResponse(
      response => new URL(response.url()).pathname === transcriptPath
    );
    await page.locator('[data-recording-transcript-open]').click();
    const readback = await reread;
    expect(readback.status()).toBe(200);
    expect(await readback.json()).toEqual(source);
    await expect(
      page.locator('[data-transcript-segment]').last()
    ).toBeDisabled();
    await expect(page.locator('[data-recording-selected] audio')).toHaveCount(
      0
    );
    expect(requests).toEqual(['GET', 'GET']);
    await capture('reload-requires-binding');
    const profile = await page.request.get(
      'http://127.0.0.1:5387/api/v1/profile',
      { headers: target.scoped }
    );
    expect(profile.status()).toBe(200);
    const actorId = String((await profile.json()).id);
    const history = await page.request.get(
      `http://127.0.0.1:5387${base}/${recording.id}/access_history`,
      { headers: target.operator }
    );
    expect(history.status()).toBe(200);
    const receipts = (await history.json()).items.filter(
      row => row.operation === 'transcript'
    );
    expect(receipts).toHaveLength(2);
    expect(new Set(receipts.map(row => row.id)).size).toBe(2);
    expect(receipts.every(row => row.actor_id === actorId)).toBe(true);
    expect(errors).toEqual([]);
    expect(prohibited).toEqual([]);
    fs.writeFileSync(
      `.codex/call-center-native-e2e/${info.project.name}-timed-transcript.json`,
      JSON.stringify(
        {
          sha: process.env.GITHUB_SHA,
          project: info.project.name,
          account_id: account,
          recording_id: recording.id,
          call_id: recording.call_id,
          synthetic: true,
          actual_dark_theme: dark,
          source_sha256: source.source_sha256,
          audio_sha256: audioSha256,
          source_segments: source.segments,
          segment_sentiments: source.segment_sentiments,
          segment_sentiment_source: source.segment_sentiment_source,
          estimates_explicitly_textual_and_independent_of_quality_and_human_review: true,
          negative_and_critical_visually_distinguished: true,
          native_audio_controls: nativeControls,
          actual_duration_seconds: position.duration,
          actual_seek_seconds: position.seconds,
          actual_player_progress_seconds: progress,
          seek_tolerance_seconds: 0.05,
          disabled_until_exact_audio_bound: true,
          source_and_audio_hash_match: true,
          seek_did_not_start_playback_or_bypass_audit: true,
          current_segment_highlighted: true,
          graphical_timeline_uses_only_authorized_source_timestamps: true,
          graphical_point_and_keyboard_seek_verified: true,
          no_per_segment_sentiment_invented: true,
          search_did_not_refetch_source: true,
          reload_withdrew_old_audio_and_requires_rebinding: true,
          native_transcript_audit_ids: receipts.map(row => row.id),
          contrast,
          screenshots,
          page_errors: errors,
          prohibited_requests: prohibited,
          original_untimed_source_case_retained: true,
          external_Nico_homologated: false,
          whole_figure20_accepted: false,
        },
        null,
        2
      ) + '\n'
    );
  } catch (error) {
    await preserveNativeChildFailure(info, 'timed-transcript', [page]).catch(
      () => null
    );
    throw error;
  } finally {
    await page.close();
  }
}
