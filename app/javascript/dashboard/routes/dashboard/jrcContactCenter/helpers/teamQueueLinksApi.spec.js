/* global axios */
import { beforeEach, describe, expect, it, vi } from 'vitest';
import API from 'dashboard/api/jrcContactCenterTeamQueues';

describe('explicit team queue API', () => {
  beforeEach(() => {
    global.axios = { get: vi.fn(), patch: vi.fn() };
  });
  it('uses a scoped bounded read and replacement contract with exact string IDs', () => {
    API.show('1', '9223372036854775807');
    API.candidates('1', '4', { page: 2, q: 'support' });
    API.update('1', '4', ['9223372036854775807'], 'reviewed-revision');
    expect(axios.get).toHaveBeenNthCalledWith(
      1,
      '/api/v1/accounts/1/jrc_contact_center/team_queue_links/9223372036854775807',
      { timeout: 20000 }
    );
    expect(axios.get).toHaveBeenNthCalledWith(
      2,
      '/api/v1/accounts/1/jrc_contact_center/team_queue_links/4/candidates',
      { params: { page: 2, q: 'support' }, timeout: 20000 }
    );
    expect(axios.patch).toHaveBeenCalledExactlyOnceWith(
      '/api/v1/accounts/1/jrc_contact_center/team_queue_links/4',
      {
        queue_ids: ['9223372036854775807'],
        expected_revision: 'reviewed-revision',
      },
      { timeout: 20000 }
    );
  });
  it.each([
    '../other',
    '0',
    '1e2',
    '1/4',
    '9223372036854775808',
    Number.MAX_SAFE_INTEGER + 1,
  ])('rejects invalid account and team identity %s before transport', value => {
    expect(() => API.show(value, '4')).toThrow('Invalid team queue context');
    expect(() => API.update('1', value, [], 'revision')).toThrow(
      'Invalid team queue context'
    );
    expect(axios.get).not.toHaveBeenCalled();
    expect(axios.patch).not.toHaveBeenCalled();
  });
});
