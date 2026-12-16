import assert from 'node:assert/strict';
import test from 'node:test';
import { observeNativeCallContext } from './call-center-browser-api.mjs';

const origin = 'http://127.0.0.1:5386';
const root = origin + '/api/v1/accounts/91/jrc_contact_center';
const response = (url, status = 200, method = 'GET') => ({
  url: () => url,
  status: () => status,
  request: () => ({ method: () => method }),
});
function observer() {
  const pending = [];
  return {
    pending,
    page: {
      waitForResponse(match) {
        return new Promise(resolve => pending.push({ match, resolve }));
      },
    },
    emit(item) {
      for (const wait of pending) if (wait.match(item)) wait.resolve(item);
    },
  };
}
test('arms context and exact call observers before navigation can start', async () => {
  const fixture = observer();
  const loaded = observeNativeCallContext(fixture.page, origin, 91, 7);
  assert.equal(fixture.pending.length, 2);
  fixture.emit(response(root + '/context'));
  fixture.emit(response(root + '/call_sessions/7'));
  const [context, call] = await loaded;
  assert.equal(context.url(), root + '/context');
  assert.equal(call.url(), root + '/call_sessions/7');
});
test('does not report readiness after context alone while call hydration is pending', async () => {
  const fixture = observer();
  let complete = false;
  const loaded = observeNativeCallContext(fixture.page, origin, 91, 7).then(
    value => {
      complete = true;
      return value;
    }
  );
  fixture.emit(response(root + '/context'));
  await Promise.resolve();
  await Promise.resolve();
  assert.equal(complete, false);
  fixture.emit(response(root + '/call_sessions/7'));
  assert.equal((await loaded)[1].status(), 200);
});
test('supports the reverse response order without losing either native read', async () => {
  const fixture = observer();
  let complete = false;
  const loaded = observeNativeCallContext(fixture.page, origin, 91, 7).then(
    value => {
      complete = true;
      return value;
    }
  );
  fixture.emit(response(root + '/call_sessions/7'));
  await Promise.resolve();
  await Promise.resolve();
  assert.equal(complete, false);
  fixture.emit(response(root + '/context'));
  assert.deepEqual(
    (await loaded).map(item => item.url()),
    [root + '/context', root + '/call_sessions/7']
  );
});
test('rejects foreign origin account call query and mutation responses', async () => {
  const fixture = observer();
  const loaded = observeNativeCallContext(fixture.page, origin, 91, 7);
  for (const wait of fixture.pending) {
    for (const item of [
      response(root.replace(':5386', ':5387') + '/context'),
      response(root.replace('accounts/91', 'accounts/92') + '/context'),
      response(root + '/call_sessions/8'),
      response(root + '/context?unit_id=3'),
      response(root + '/context', 200, 'POST'),
    ])
      assert.equal(wait.match(item), false);
  }
  fixture.emit(response(root + '/context'));
  fixture.emit(response(root + '/call_sessions/7'));
  await loaded;
});
test('observes denial instead of masking it with a success-only predicate', async () => {
  const fixture = observer();
  const loaded = observeNativeCallContext(fixture.page, origin, 91, 7);
  fixture.emit(response(root + '/context', 403));
  fixture.emit(response(root + '/call_sessions/7', 404));
  assert.deepEqual(
    (await loaded).map(item => item.status()),
    [403, 404]
  );
});
test('rejects invalid selectors before registering any observer', () => {
  for (const args of [
    ['https://example.invalid', 91, 7],
    [origin, 0, 7],
    [origin, 91, '7/8'],
    [origin, true, 7],
    [origin, 91, null],
    [origin, 91, 1.5],
  ]) {
    const fixture = observer();
    assert.throws(
      () => observeNativeCallContext(fixture.page, ...args),
      TypeError
    );
    assert.equal(fixture.pending.length, 0);
  }
});
