import { expect } from '@playwright/test';
import fs from 'node:fs';
import { isBrowserApiPathResponse } from './call-center-browser-api.mjs';

// Extends the existing owned native team case. Only synthetic local resources;
// a queue link neither grants participation nor applies a strategy to a PABX.
export async function verifyTeamQueueManagement(
  page,
  info,
  session,
  api,
  beforeCount
) {
  expect(new URL(page.url()).origin).toBe('http://127.0.0.1:5386');
  const teamId = await page
    .locator('[data-resource-row]')
    .getAttribute('data-resource-id');
  expect(teamId).toMatch(/^[1-9][0-9]*$/);
  const teamQuery = new URL(page.url()).searchParams.get('teams_q');
  const queueName = `SYNTHETIC team DAC target ${info.project.name}`;
  const created = await page.request.post(`${api}/queues`, {
    headers: session.administrator,
    data: {
      queue: {
        name: queueName,
        code: `TEAM-DAC-${info.project.name}`,
        unit_id: session.unit_id,
        service_kind: 'whatsapp',
      },
    },
  });
  expect(created.status()).toBe(201);
  const queue = (await created.json()).item;
  const linkUrl = `${api}/team_queue_links/${teamId}`;
  const previous = await page.request.get(linkUrl, {
    headers: session.administrator,
  });
  expect(previous.status()).toBe(200);
  const revision = (await previous.json()).item.revision;
  const linked = await page.request.patch(linkUrl, {
    headers: session.administrator,
    data: { queue_ids: [String(queue.id)], expected_revision: revision },
  });
  expect(linked.status()).toBe(200);
  expect((await linked.json()).item.queues.map(row => row.id)).toEqual([
    String(queue.id),
  ]);
  await page.locator('[data-edit]').click();
  await page.locator('[data-team-tab="distribution"]').click();
  const panel = page.locator('[data-team-policy="distribution"]');
  await expect(panel.locator('[data-team-policy-queue]')).toHaveValue(
    String(queue.id)
  );
  const manage = panel.locator('[data-team-policy-manage]');
  const destination = new URL(await manage.getAttribute('href'), page.url());
  expect(destination.pathname).toBe(
    `/app/accounts/${session.account_id}/contact-center/control-desk/queues`
  );
  expect(destination.searchParams.get('queues_tab')).toBe('queues');
  expect(destination.searchParams.get('queues_q')).toBe(queueName);
  expect(destination.searchParams.get('teams_q')).toBe(teamQuery);
  expect(destination.searchParams.get('queues_page')).toBe('1');
  await page.screenshot({
    path: `.codex/call-center-native-e2e/${info.project.name}-team-queue-distribution-source.png`,
    fullPage: true,
  });
  const fetched = page.waitForResponse(
    response =>
      isBrowserApiPathResponse(response, page.url(), `${api}/queues`, 'GET') &&
      new URL(response.url()).searchParams.get('q') === queueName
  );
  await manage.click();
  const response = await fetched;
  expect(response.status()).toBe(200);
  expect((await response.json()).items.map(row => row.id)).toEqual([queue.id]);
  const row = page.locator(`[data-resource-id="${queue.id}"]`);
  await expect(row).toContainText(queueName);
  await row.locator('[data-edit]').click();
  await expect(
    page.getByRole('dialog').getByLabel('Nome', { exact: true })
  ).toHaveValue(queueName);
  await expect(
    page.getByRole('dialog').locator('select[name="unit_id"]')
  ).toHaveValue(String(queue.unit_id));
  expect(
    await page.evaluate(
      () => document.documentElement.scrollWidth <= innerWidth
    )
  ).toBe(true);
  const dark = await page
    .locator('html')
    .evaluate(element => element.classList.contains('dark'));
  expect(dark).toBe(info.project.name.endsWith('dark'));
  await page.screenshot({
    path: `.codex/call-center-native-e2e/${info.project.name}-team-queue-distribution-native-management.png`,
    fullPage: true,
  });
  const after = await page.request.get(
    `${api}/queue_memberships?page=1&per_page=100`,
    { headers: session.administrator }
  );
  expect(after.status()).toBe(200);
  const afterCount = (await after.json()).meta.total;
  expect(afterCount).toBe(beforeCount);
  fs.writeFileSync(
    `.codex/call-center-native-e2e/${info.project.name}-team-queue-native-management.json`,
    JSON.stringify(
      {
        sha: process.env.GITHUB_SHA,
        project: info.project.name,
        synthetic: true,
        account_id: String(session.account_id),
        team_id: teamId,
        queue_id: String(queue.id),
        queue_name: queueName,
        unit_id: String(queue.unit_id),
        native_list_GET_status: response.status(),
        destination_path: destination.pathname,
        route_query: Object.fromEntries(destination.searchParams),
        native_queue_editor_opened: true,
        team_return_context_preserved: teamQuery,
        queue_membership_count_before: beforeCount,
        queue_membership_count_after: afterCount,
        actual_dark_theme: dark,
        horizontal_overflow: false,
        external_PABX_homologated: false,
      },
      null,
      2
    )
  );
}
