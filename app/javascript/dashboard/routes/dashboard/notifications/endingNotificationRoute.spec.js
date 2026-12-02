import { describe, expect, it } from 'vitest';
import { endingNotificationRoute } from './endingNotificationRoute';

const notice = target => ({
  id: 8,
  account_id: 1,
  notification_type: 'contact_center_ending_action',
  primary_actor_type: 'JrcContactCenter::EndingDestinationExecution',
  primary_actor_id: 21,
  primary_actor: { id: 21, account_id: 1, meta: {} },
  meta: { origin: 'native_ending_action', ending_target: target },
});

describe('native ending notification route is only a selector', () => {
  it.each([
    [
      { kind: 'project_task', id: '19', project_id: '7' },
      {
        name: 'jrc_projects_detail',
        params: { accountId: '1', projectId: '7' },
        query: { tab: 'board', taskId: '19' },
      },
    ],
    [
      { kind: 'crm_lead', id: '19' },
      {
        name: 'crm_leads',
        params: { accountId: '1' },
        query: { leadId: '19' },
      },
    ],
    [
      { kind: 'crm_activity', id: '19' },
      {
        name: 'crm_activities',
        params: { accountId: '1' },
        query: { activityId: '19' },
      },
    ],
    [
      { kind: 'service_desk_ticket', id: '19' },
      {
        name: 'jrc_service_desk_detail',
        params: { accountId: '1', ticketId: '19' },
      },
    ],
  ])(
    'uses the existing fixed native route for %j without mutating the notice',
    (target, route) => {
      const input = notice(target);
      const original = JSON.stringify(input);
      expect(endingNotificationRoute(input, '1')).toEqual(route);
      expect(JSON.stringify(input)).toBe(original);
    }
  );

  it.each([
    ['account_id', 2],
    ['primary_actor_id', 22],
    ['primary_actor_type', 'User'],
    ['notification_type', 'assigned_conversation_new_message'],
    ['primary_actor_id', Number.MAX_SAFE_INTEGER + 1],
  ])('refuses a changed outer identity %s', (key, value) => {
    const input = { ...notice({ kind: 'crm_lead', id: '19' }), [key]: value };
    expect(endingNotificationRoute(input, '1')).toBeNull();
  });

  it.each([
    { id: 22, account_id: 1 },
    { id: 21, account_id: 2 },
    { id: '0', account_id: 1 },
    { id: 21 },
    null,
  ])('refuses an unavailable or inconsistent native actor %j', actor => {
    const input = {
      ...notice({ kind: 'crm_activity', id: '19' }),
      primary_actor: actor,
    };
    expect(endingNotificationRoute(input, '1')).toBeNull();
  });

  it.each([
    null,
    { kind: 'url', id: '19', url: 'https://example.invalid' },
    { kind: 'project_task', id: '19' },
    { kind: 'crm_lead', id: '../2' },
    { kind: 'crm_activity', id: 19 },
    { kind: 'service_desk_ticket', id: '-1' },
  ])('never turns an invalid target into an arbitrary route %j', target => {
    expect(endingNotificationRoute(notice(target), '1')).toBeNull();
  });

  it('rejects a foreign current account and ignores an untrusted URL for a valid fixed target', () => {
    const input = notice({
      kind: 'crm_lead',
      id: '19',
      url: 'https://example.invalid',
      account_id: 99,
    });
    expect(endingNotificationRoute(input, '2')).toBeNull();
    expect(endingNotificationRoute(input, '1')).toEqual({
      name: 'crm_leads',
      params: { accountId: '1' },
      query: { leadId: '19' },
    });
    input.meta.origin = 'unverified';
    expect(endingNotificationRoute(input, '1')).toBeNull();
  });
});
