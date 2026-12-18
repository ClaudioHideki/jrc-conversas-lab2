import { openNativeRecordingList } from './call-center-native-recording-navigation.mjs';
import { expect } from '@playwright/test';
import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import { measureLocatorTextContrast } from './call-center-text-contrast.mjs';
import {
  observeNativeChild,
  preserveNativeChildFailure,
} from './call-center-native-child-failure.mjs';

// Read-only browser and authenticated native APIs. Existing, explicitly owned
// synthetic calls/legs/queue links supply the data; no authorization is mocked.
export async function verifyNativeRecordingPeopleFilters(
  parent,
  info,
  target,
  foreignTarget
) {
  const account = String(target.account_id);
  const source = target.people_filter_context;
  const root = `/api/v1/accounts/${account}/jrc_contact_center`;
  const origin = 'http://127.0.0.1:5387';
  const pages = [];
  const screenshots = [];
  const errors = [];
  const prohibited = [];
  const dark = info.project.name.endsWith('dark');
  const waitFor = (page, endpoint, criteria) =>
    page.waitForResponse(response => {
      const url = new URL(response.url());
      return (
        response.request().method() === 'GET' &&
        url.pathname === `${root}/${endpoint}` &&
        Object.entries(criteria).every(
          ([key, value]) => url.searchParams.get(key) === String(value)
        )
      );
    });
  const open = async (auth, total) => {
    const page = await parent.context().newPage();
    pages.push(page);
    observeNativeChild(page);
    page.on('pageerror', error => errors.push(error.message));
    await page.addInitScript(
      ({ headers, isDark }) => {
        Reflect.set(window, '__SYNTHETIC_AUTH__', headers);
        document.addEventListener('DOMContentLoaded', () =>
          document.documentElement.classList.toggle('dark', isDark)
        );
      },
      { headers: auth, isDark: dark }
    );
    await page.route('**/*', route => {
      const request = route.request();
      const url = new URL(request.url());
      const outside =
        ['http:', 'https:'].includes(url.protocol) &&
        !['http://127.0.0.1:5386', origin].includes(url.origin);
      if (outside || !['GET', 'HEAD'].includes(request.method())) {
        prohibited.push(`${request.method()} ${url.pathname}`);
        return route.abort('blockedbyclient');
      }
      return route.continue();
    });
    await openNativeRecordingList(page, {
      url: `/app/accounts/${account}/contact-center/gravacoes?native_navigation=1`,
      accountId: account,
      total,
      rows: 20,
    });
    return page;
  };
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
    const path = `.codex/call-center-native-e2e/${info.project.name}-recording-people-${stage}.png`;
    await page.screenshot({ path, fullPage: true });
    screenshots.push(path);
  };
  const apply = async (page, criteria) => {
    const pending = waitFor(page, 'recordings', criteria);
    await page
      .locator('[data-scoped-recordings] form button[type="submit"]')
      .click();
    const response = await pending;
    expect(response.status()).toBe(200);
    const body = await response.json();
    expect(body.account_id).toBe(account);
    return body;
  };
  try {
    const operator = await open(target.operator, 21);
    await expect(operator.locator('[data-recording-row]')).toHaveCount(20);
    await expect(operator.locator('[data-recording-team-filter]')).toHaveCount(
      0
    );
    const actorOptions = await operator.request.get(
      `${origin}${root}/recordings/attendants`,
      { headers: target.operator }
    );
    expect(actorOptions.status()).toBe(200);
    const choices = await actorOptions.json();
    expect(choices.items.map(row => row.id)).toEqual([
      source.last_attendant_id,
    ]);
    const previous = await operator.request.get(`${origin}${root}/recordings`, {
      headers: target.operator,
      params: { attendant_id: source.previous_participant_id },
    });
    expect(previous.status()).toBe(200);
    const previousPage = await previous.json();
    expect(previousPage.meta.total).toBe(0);
    const selector = operator.locator(
      '[data-recording-attendant-filter] select'
    );
    await expect(
      selector.locator(`option[value="${source.last_attendant_id}"]`)
    ).toHaveCount(1);
    await selector.selectOption(source.last_attendant_id);
    const first = await apply(operator, {
      attendant_id: source.last_attendant_id,
      page: 1,
    });
    expect(first.meta.total).toBe(21);
    const nativeRowAttendant = choices.items[0];
    first.items.forEach(row =>
      expect(row.attendant).toEqual(nativeRowAttendant)
    );
    const rowNames = operator.locator(
      '[data-recording-column="ATTENDANT"] > span:last-child'
    );
    await expect(rowNames).toHaveCount(20);
    await expect(rowNames).toHaveText(Array(20).fill(nativeRowAttendant.name));
    const next = waitFor(operator, 'recordings', {
      attendant_id: source.last_attendant_id,
      page: 2,
    });
    await operator
      .getByRole('navigation', { name: 'Gestão de gravações', exact: true })
      .getByRole('button', { name: 'Próxima', exact: true })
      .click();
    expect((await (await next).json()).meta.page).toBe(2);
    const reload = waitFor(operator, 'recordings', {
      attendant_id: source.last_attendant_id,
      page: 2,
    });
    await operator.reload();
    expect((await (await reload).json()).meta.total).toBe(21);
    await expect(selector).toHaveValue(source.last_attendant_id);
    await expect(operator.locator('[data-recording-row]')).toHaveCount(1);
    await expect(rowNames).toHaveText([nativeRowAttendant.name]);
    await expect(
      selector.locator(`option[value="${source.last_attendant_id}"]`)
    ).toHaveText(nativeRowAttendant.name);
    await expect(selector).toBeEnabled();
    await expect(
      operator.locator('[data-recording-attendant-filter] [role="status"]')
    ).toHaveCount(0);
    await capture(operator, 'last-attendant-reloaded');
    const quality = waitFor(operator, 'recordings/quality_report', {
      attendant_id: source.last_attendant_id,
    });
    await operator.locator('[data-recordings-mode="quality"]').click();
    const qualityResponse = await quality;
    expect(qualityResponse.status()).toBe(200);
    const metrics = await qualityResponse.json();
    expect(metrics.quality_summary.universe).toBe(21);
    expect(metrics.meta).toMatchObject({ page: 1, total: 21 });
    expect(metrics.items).toHaveLength(20);
    metrics.items.forEach(row =>
      expect(row.attendant).toEqual(nativeRowAttendant)
    );
    await expect(rowNames).toHaveCount(metrics.items.length);
    await expect(rowNames).toHaveText(
      metrics.items.map(row => row.attendant.name)
    );
    const qualityRowIds = await operator
      .locator('[data-recording-row]')
      .evaluateAll(rows =>
        rows.map(row => row.getAttribute('data-recording-row'))
      );
    expect(qualityRowIds).toEqual(metrics.items.map(row => String(row.id)));
    expect(
      new URL(operator.url()).searchParams.get('recordings_attendant_id')
    ).toBe(source.last_attendant_id);
    await capture(operator, 'same-native-quality-cohort');
    const denied = await operator.request.get(`${origin}${root}/recordings`, {
      headers: target.operator,
      params: { team_id: source.team_id },
    });
    expect(denied.status()).toBe(401);
    expect(await denied.text()).not.toContain(source.team_name);

    // The scoped agent sees unit A (21); the explicit GROUP administrator also
    // sees the one unit B record. Applying the current team filter returns 21.
    const admin = await open(target.administrator, 22);
    await expect(admin.locator('[data-recording-row]')).toHaveCount(20);
    await expect(admin.locator('[data-recording-team-filter]')).toBeVisible();
    await expect(admin.locator('[data-recording-team-filter] > p')).toContainText(
      'vínculos atuais'
    );
    const teamSelect = admin.locator('[data-recording-team-filter] select');
    await expect(
      teamSelect.getByRole('option', { name: source.team_name, exact: true })
    ).toHaveCount(1);
    await teamSelect.selectOption(source.team_id);
    const adminAttendant = admin.locator(
      '[data-recording-attendant-filter] select'
    );
    await expect(
      adminAttendant.locator(`option[value="${source.last_attendant_id}"]`)
    ).toHaveCount(1);
    await adminAttendant.selectOption(source.last_attendant_id);
    const combined = await apply(admin, {
      team_id: source.team_id,
      attendant_id: source.last_attendant_id,
    });
    expect(combined.meta.total).toBe(21);
    const currentTeam = await admin.request.get(
      `${origin}${root}/team_queue_links/${source.team_id}`,
      { headers: target.administrator }
    );
    expect(currentTeam.status()).toBe(200);
    const currentLinks = (await currentTeam.json()).item.queues.map(
      row => row.id
    );
    expect(currentLinks).toEqual([source.queue_id]);
    const contrast = await measureLocatorTextContrast(
      admin.locator('[data-recording-team-filter] > p')
    );
    expect(contrast.ratio).toBeGreaterThanOrEqual(4.5);
    await capture(admin, 'current-queue-team-and-last-attendant');
    const all = await admin.request.get(`${origin}${root}/recordings`, {
      headers: target.administrator,
      params: {
        team_id: source.team_id,
        attendant_id: source.last_attendant_id,
        page: 1,
        per_page: 100,
      },
    });
    expect(all.status()).toBe(200);
    const expectedIds = (await all.json()).items.map(row => row.id);
    expect(expectedIds).toHaveLength(21);
    const [csv, download] = await Promise.all([
      waitFor(admin, 'reports/recordings/export', {
        team_id: source.team_id,
        attendant_id: source.last_attendant_id,
      }),
      admin.waitForEvent('download'),
      admin.locator('[data-export-recording-report]').click(),
    ]);
    expect(csv.status()).toBe(200);
    const file = `.codex/call-center-native-e2e/${info.project.name}-recording-people.csv`;
    await download.saveAs(file);
    const bytes = fs.readFileSync(file);
    const digest = createHash('sha256').update(bytes).digest('hex');
    expect(digest).toBe(csv.headers()['x-content-sha256']);
    const ids = JSON.parse(
      execFileSync(
        'bundle',
        [
          'exec',
          'ruby',
          '-rcsv',
          '-rjson',
          '-e',
          'puts JSON.generate(CSV.read(ARGV.fetch(0)).drop(1).map(&:first))',
          file,
        ],
        {
          cwd: process.env.GITHUB_WORKSPACE,
          timeout: 15000,
          maxBuffer: 128 * 1024,
          encoding: 'utf8',
        }
      )
    );
    expect(ids.sort()).toEqual([...expectedIds].sort());
    await capture(admin, 'native-combined-filter-CSV');
    const combinedQuality = waitFor(admin, 'recordings/quality_report', {
      team_id: source.team_id,
      attendant_id: source.last_attendant_id,
    });
    await admin.locator('[data-recordings-mode="quality"]').click();
    const combinedQualityResponse = await combinedQuality;
    expect(combinedQualityResponse.status()).toBe(200);
    const combinedMetrics = await combinedQualityResponse.json();
    expect(combinedMetrics.quality_summary.universe).toBe(21);
    expect(combinedMetrics.meta.total).toBe(21);
    await capture(admin, 'combined-native-quality');
    const foreign = await admin.request.get(
      `${origin}${root}/recordings/attendants`,
      { headers: foreignTarget.administrator }
    );
    expect(foreign.status()).toBe(401);
    expect(await foreign.text()).not.toContain(choices.items[0].name);
    expect(errors).toEqual([]);
    expect(prohibited).toEqual([]);
    fs.writeFileSync(
      `.codex/call-center-native-e2e/${info.project.name}-recording-people-filters.json`,
      JSON.stringify(
        {
          sha: process.env.GITHUB_SHA,
          project: info.project.name,
          account_id: account,
          synthetic: true,
          actual_dark_theme: dark,
          last_attendant_id: source.last_attendant_id,
          previous_participant_excluded: true,
          operator_total: first.meta.total,
          native_lookup_ids: choices.items.map(row => row.id),
          native_row_attendant: {
            id: nativeRowAttendant.id,
            name: nativeRowAttendant.name,
            initial_rows: first.items.length,
            quality_page: metrics.meta.page,
            quality_rows: metrics.items.length,
            quality_row_ids: qualityRowIds,
            actual_UI_matches_lookup_after_reload_and_quality: true,
          },
          previous_attendant_status: previous.status(),
          previous_attendant_total: previousPage.meta.total,
          native_quality_universe: metrics.quality_summary.universe,
          native_pagination_and_reload: true,
          team_id: source.team_id,
          team_semantics: 'current_queue_links_not_historical_team',
          team_requires_native_authority_status: denied.status(),
          native_combined_total: combined.meta.total,
          native_combined_quality_universe:
            combinedMetrics.quality_summary.universe,
          native_filtered_ids: expectedIds,
          CSV: { ids, sha256: digest, actual_UI_download: true, file },
          foreign_account_status: foreign.status(),
          native_current_queue_links_verified: true,
          contrast,
          screenshots,
          errors,
          prohibited,
          selected_queue_id: source.queue_id,
          native_current_queue_link_ids: currentLinks,
          no_provider_command_or_real_permission_change: true,
          whole_figure_or_Part1_accepted: false,
        },
        null,
        2
      ) + '\n'
    );
  } catch (failure) {
    await preserveNativeChildFailure(info, 'recording-people', pages).catch(
      () => null
    );
    throw failure;
  } finally {
    await Promise.all(pages.map(page => page.close()));
  }
}
