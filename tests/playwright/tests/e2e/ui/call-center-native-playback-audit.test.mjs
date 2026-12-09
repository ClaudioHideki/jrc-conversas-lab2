import test from 'node:test';
import assert from 'node:assert/strict';
import { isNativePlaybackAudit } from './call-center-native-playback-audit.mjs';

const path =
  'http://127.0.0.1:5387/api/v1/accounts/42/jrc_contact_center/recordings/73/reproduce';
test('permits only the selected recording native audit', () => {
  assert.equal(isNativePlaybackAudit(new URL(path), 'POST', '42', '73'), true);
});
for (const [name, url, method] of [
  ['other account', path.replace('accounts/42', 'accounts/43'), 'POST'],
  ['other recording', path.replace('recordings/73', 'recordings/74'), 'POST'],
  ['external server', path.replace('127.0.0.1', 'external.example.test'), 'POST'],
  ['frontend server', path.replace(':5387', ':5386'), 'POST'],
  ['other write', path.replace('/reproduce', '/quality_review'), 'POST'],
  ['other method', path, 'PATCH'],
  ['query redirection', path + '?target=other', 'POST'],
  ['credentials in URL', path.replace('http://', 'http://user@'), 'POST'],
]) {
  test('rejects ' + name, () => {
    assert.equal(isNativePlaybackAudit(new URL(url), method, '42', '73'), false);
  });
}
