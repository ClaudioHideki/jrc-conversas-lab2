import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import API from './recordingActionTimelineApi';

let http;
beforeEach(() => {
  http = { get: vi.fn() };
  vi.stubGlobal('axios', http);
});
afterEach(() => vi.unstubAllGlobals());

describe('recording action timeline transport', () => {
  it('uses one read-only source endpoint, preserving bigint IDs and abort signals', () => {
    const signal = new AbortController().signal;
    API.page('1', '9007199254740993', 'tasks', 2, { signal });
    expect(http.get).toHaveBeenCalledWith(
      '/api/v1/accounts/1/jrc_contact_center/recordings/9007199254740993/action_timeline',
      { params: { source: 'tasks', page: 2 }, signal, timeout: 20000 }
    );
  });

  it.each(['../effects', '1\n', 0, Number.MAX_SAFE_INTEGER + 1])(
    'rejects unsafe recording identity %s before any network call',
    id => {
      expect(() => API.page('1', id, 'tasks')).toThrow();
      expect(http.get).not.toHaveBeenCalled();
    }
  );

  it.each([
    ['all', 1],
    ['tasks', 0],
    ['tasks', 1.5],
    ['tasks', 1000001],
  ])('rejects source %s or page %s outside the contract', (source, page) => {
    expect(() => API.page('1', '5', source, page)).toThrow();
    expect(http.get).not.toHaveBeenCalled();
  });
});
