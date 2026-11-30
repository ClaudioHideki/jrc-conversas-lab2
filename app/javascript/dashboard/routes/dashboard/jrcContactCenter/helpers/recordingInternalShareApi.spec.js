/* global axios */
import { beforeEach, describe, expect, it, vi } from 'vitest';
import API, {
  nativeRecordingId,
  recordingLinkTarget,
  recordingInternalPath,
  validInternalShare,
} from './recordingInternalShareApi';

const request = '11111111-1111-4111-8111-111111111111';
const receipt = () => ({
  contract_version: 1,
  account_id: '1',
  recording_id: '11',
  call_session_id: '7',
  request_id: request,
  audit_id: '30',
  path: recordingInternalPath('1', '11', '7'),
});
beforeEach(() => {
  global.axios = { get: vi.fn(), post: vi.fn() };
});

describe('internal recording navigation contract', () => {
  it('prepares only an authenticated path and reopens using exact expected call identity', () => {
    API.prepare('1', '11', '7', request);
    API.readLink('1', '11', '7');
    expect(axios.post).toHaveBeenCalledExactlyOnceWith(
      '/api/v1/accounts/1/jrc_contact_center/recordings/11/internal_share',
      { call_session_id: '7', request_id: request },
      { timeout: 20000 }
    );
    expect(axios.get).toHaveBeenCalledExactlyOnceWith(
      '/api/v1/accounts/1/jrc_contact_center/recordings/11',
      { params: { call_session_id: '7' }, timeout: 20000 }
    );
    expect(validInternalShare(receipt(), '1', '11', '7', request)).toBe(true);
    expect(
      recordingLinkTarget({ recording_id: '11', call_session_id: '7' })
    ).toEqual({ id: '11', call_session_id: '7' });
    expect(recordingLinkTarget({})).toBeNull();
  });
  it.each([
    '0',
    '01',
    '../12',
    '1e2',
    '9223372036854775808',
    Number.MAX_SAFE_INTEGER + 1,
    ['11'],
  ])('rejects ambiguous or unsafe identity %j before transport', value => {
    expect(() => nativeRecordingId(value)).toThrow();
    expect(() => API.prepare('1', value, '7', request)).toThrow();
    expect(axios.post).not.toHaveBeenCalled();
  });
  it.each([
    { account_id: '2' },
    { call_session_id: '8' },
    { recording_id: '12' },
    { request_id: 'different' },
    { audit_id: 30 },
    { path: 'https://example.test' },
    {
      path: '/app/accounts/1/contact-center/gravacoes?recording_id=11&call_session_id=7&token=opaque',
    },
  ])('rejects a mismatched or noncanonical receipt %j', change => {
    expect(
      validInternalShare({ ...receipt(), ...change }, '1', '11', '7', request)
    ).toBe(false);
  });
  it('preserves bigint IDs without numeric rounding and rejects incomplete links', () => {
    expect(nativeRecordingId('9223372036854775807')).toBe(
      '9223372036854775807'
    );
    expect(() => recordingLinkTarget({ recording_id: '11' })).toThrow();
    expect(() =>
      recordingLinkTarget({ recording_id: '11', call_session_id: ['7'] })
    ).toThrow();
  });
});
