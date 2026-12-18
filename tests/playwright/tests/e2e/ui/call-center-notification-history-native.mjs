import { expect } from '@playwright/test';
import fs from 'node:fs';
import { openNativeRecordingList } from './call-center-native-recording-navigation.mjs';
import { measureLocatorTextContrast } from './call-center-text-contrast.mjs';

// Actual native services create the isolated graph before this browser journey.
// This proves persisted HTTP/UI history, not asynchronous broker or provider delivery.
export async function verifyNativeNotificationHistory(parent, info, target, foreignHeaders) {
  const source = target.notification_history;
  const account = String(target.account_id);
  const root = `/api/v1/accounts/${account}`;
  const endpoint = `${root}/jrc_contact_center/recordings/${source.recording_id}/action_timeline`;
  const origin = 'http://127.0.0.1:5387';
  const page = await parent.context().newPage();
  const errors = [];
  const prohibited = [];
  const screenshots = [];
  const dark = info.project.name.endsWith('dark');
  const copy = JSON.parse(fs.readFileSync('app/javascript/dashboard/i18n/locale/en/jrcContactCenter.json', 'utf8')).JRC_CONTACT_CENTER.ENDING_NOTIFICATIONS;
  page.on('pageerror', error => errors.push(error.message));
  await page.route('**/*', route => {
    const request = route.request();
    const url = new URL(request.url());
    if ((['http:', 'https:'].includes(url.protocol) &&
      !['http://127.0.0.1:5386', origin].includes(url.origin)) ||
      !['GET', 'HEAD'].includes(request.method())) {
      prohibited.push(`${request.method()} ${url.pathname}`);
      return route.abort('blockedbyclient');
    }
    return route.continue();
  });
  await page.addInitScript(({ auth, isDark }) => {
    Reflect.set(window, '__SYNTHETIC_AUTH__', auth);
    document.addEventListener('DOMContentLoaded', () => document.documentElement.classList.toggle('dark', isDark));
  }, { auth: target.operator, isDark: dark });
  const capture = async name => {
    expect(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth)).toBe(true);
    expect(await page.evaluate(() => document.documentElement.classList.contains('dark'))).toBe(dark);
    const visibleEvent = page.locator(`[data-timeline-event="${source.event_id}"]`);
    await visibleEvent.scrollIntoViewIfNeeded();
    await expect(visibleEvent).toBeInViewport();
    const path = `.codex/call-center-native-e2e/${info.project.name}-native-notification-${name}.png`;
    await page.screenshot({ path, fullPage: true });
    screenshots.push(path);
  };
  const nativeRead = headers => parent.request.get(origin + endpoint, { headers, params: { source: 'notifications', page: 1 } });
  const pendingHistory = () => page.waitForResponse(response => {
    const url = new URL(response.url());
    return response.request().method() === 'GET' && url.pathname === endpoint &&
      url.searchParams.get('source') === 'notifications' && url.searchParams.get('page') === '1';
  });
  const show = async reload => {
    await openNativeRecordingList(page, {
      url: `/app/accounts/${account}/contact-center/gravacoes?native_navigation=1&recordings_q=${encodeURIComponent(source.call_id)}`,
      accountId: account, total: 1, rows: 1, ids: [source.recording_id], reload,
    });
    await page.locator('[data-recording-details]').click();
    const read = pendingHistory();
    await page.locator('[data-recording-actions-open]').click();
    const response = await read;
    expect(response.status()).toBe(200);
    const body = await response.json();
    await expect(page.locator('[data-timeline-source][aria-busy="true"]')).toHaveCount(0);
    return body;
  };
  const chronologicalHistory = async () => {
    const rows = await page.locator('[data-timeline-events] > [data-timeline-event]').evaluateAll(elements => elements.map(element => ({
      id: element.getAttribute('data-timeline-event'),
      occurred_at: element.querySelector(':scope > time')?.getAttribute('datetime'),
    })));
    expect(rows.length).toBeGreaterThan(1);
    expect(new Set(rows.map(row => row.id)).size).toBe(rows.length);
    const timestamps = rows.map(row => Date.parse(row.occurred_at));
    expect(timestamps.every(Number.isFinite)).toBe(true);
    expect(timestamps).toEqual([...timestamps].sort((a, b) => b - a));
    expect(rows).toContainEqual({ id: source.event_id, occurred_at: source.occurred_at });
    return rows;
  };
  try {
    const response = await nativeRead(target.operator);
    expect(response.status()).toBe(200);
    const body = await response.json();
    expect(body).toMatchObject({
      account_id: account, recording_id: source.recording_id,
      call_session_id: source.call_session_id, call_id: source.call_id,
      source: 'notifications', coverage: 'authorized_native_events',
      meta: { page: 1, per_page: 20, total: 1, pages: 1 },
    });
    expect(body.items).toHaveLength(1);
    const event = body.items[0];
    expect(event).toMatchObject({
      id: source.event_id, event_type: 'notification_delivery', notification_state: 'delivered',
      native_event: 'ending_notification.delivered', occurred_at: source.occurred_at,
      actor: { kind: 'user', id: source.operator_user_id, name: source.operator_name },
      correlation_id: source.correlation_id,
      target: { kind: 'project_task', id: source.task_id, project_id: source.project_id },
      current: { title: source.task_title, assignee: { id: source.operator_user_id, name: source.operator_name } },
    });
    const foreign = await nativeRead(foreignHeaders);
    expect([401, 403, 404]).toContain(foreign.status());
    expect(await foreign.text()).not.toContain(source.task_title);
    const viewer = await nativeRead(target.scoped);
    expect([401, 403, 404]).toContain(viewer.status());
    expect(await viewer.text()).not.toContain(source.task_title);
    const feedPath = origin + root + '/notifications';
    const feed = await parent.request.get(feedPath, { headers: target.operator });
    expect(feed.status()).toBe(200);
    const own = (await feed.json()).data.payload.filter(row => row.notification_type === 'contact_center_ending_action');
    expect(own).toHaveLength(1);
    expect(String(own[0].id)).toBe(source.notification_id);
    expect(String(own[0].primary_actor_id)).toBe(source.execution_id);
    expect(JSON.stringify(own)).not.toContain(source.task_title);
    const otherFeed = await parent.request.get(feedPath, { headers: target.administrator });
    expect(otherFeed.status()).toBe(200);
    expect((await otherFeed.json()).data.payload.some(row => String(row.id) === source.notification_id)).toBe(false);
    expect((await show(false)).items).toEqual(body.items);
    const row = page.locator(`[data-timeline-event="${source.event_id}"]`);
    await expect(row).toBeVisible();
    await expect(row.locator('[data-timeline-notification-event]')).toHaveText(copy.DELIVERED);
    await expect(row).toContainText(source.operator_name);
    await expect(row).toContainText(source.task_title);
    await expect(row.locator('time').first()).toHaveAttribute('datetime', source.occurred_at);
    await expect(row.locator('[data-timeline-open]')).toHaveCount(1);
    await expect(page.locator('[data-recording-action-timeline]')).not.toContainText(target.manual_task_destination.hidden_project_name);
    const contrast = await measureLocatorTextContrast(row.locator('h4'));
    expect(contrast.ratio).toBeGreaterThanOrEqual(4.5);
    const chronology = await chronologicalHistory();
    await capture('persisted-history');
    expect((await show(true)).items).toEqual(body.items);
    await expect(row.locator('[data-timeline-notification-event]')).toHaveText(copy.DELIVERED);
    expect(await chronologicalHistory()).toEqual(chronology);
    await capture('reloaded-history');
    const after = await nativeRead(target.operator);
    expect((await after.json()).items).toEqual(body.items);
    expect(errors).toEqual([]);
    expect(prohibited).toEqual([]);
    fs.writeFileSync(`.codex/call-center-native-e2e/${info.project.name}-native-notification-history.json`, JSON.stringify({
      sha: process.env.GITHUB_SHA, project: info.project.name, account_id: account,
      synthetic: true, notification_event: event, native_owner_feed: own.map(row => ({ id: row.id, primary_actor_id: row.primary_actor_id })),
      foreign_status: foreign.status(), viewer_status: viewer.status(), exact_native_history_after_reload: true,
      native_services_and_current_authority: true, native_ACW_independent: true,
      broker_worker_acceptance: false, external_provider_homologated: false,
      actual_dark: dark, contrast, screenshots, chronological_native_events: chronology, no_browser_writes: true,
      whole_Part1_accepted: false,
    }, null, 2) + '\n');
  } finally {
    await page.close();
  }
}
