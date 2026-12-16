import assert from 'node:assert/strict';
import test from 'node:test';
import fs from 'node:fs';
import {
  bindBrowserApiResponse,
  isBrowserApiPathResponse,
  isBrowserApiResponse,
} from './call-center-browser-api.mjs';

const browser =
  'http://127.0.0.1:5386/app/accounts/91/contact-center/control-desk/hours?calendar_unit=22';
const api =
  'http://127.0.0.1:5387/api/v1/accounts/91/jrc_contact_center/queue_calendars/33';
const response = (url, method = 'PATCH') => ({
  url: () => url,
  request: () => ({ method: () => method }),
});
const proxied =
  'http://127.0.0.1:5386/api/v1/accounts/91/jrc_contact_center/queue_calendars/33';

test('matches the actual browser mutation through its own preview origin', () => {
  assert.equal(
    isBrowserApiResponse(response(proxied), browser, api, 'PATCH'),
    true
  );
});
test('reproduces the previous impossible comparison with the direct Rails URL', () => {
  assert.notEqual(proxied, api);
  assert.equal(
    isBrowserApiResponse(response(api), browser, api, 'PATCH'),
    false
  );
});
test('rejects a response from a different preview or a foreign origin', () => {
  assert.equal(
    isBrowserApiResponse(
      response(proxied.replace(':5386', ':5385')),
      browser,
      api,
      'PATCH'
    ),
    false
  );
  assert.equal(
    isBrowserApiResponse(
      response(proxied.replace('127.0.0.1', 'example.invalid')),
      browser,
      api,
      'PATCH'
    ),
    false
  );
});
test('rejects a different account despite the same endpoint and method', () => {
  assert.equal(
    isBrowserApiResponse(
      response(proxied.replace('accounts/91', 'accounts/92')),
      browser,
      api,
      'PATCH'
    ),
    false
  );
});
test('rejects a different native queue', () => {
  assert.equal(
    isBrowserApiResponse(
      response(proxied.replace('/33', '/34')),
      browser,
      api,
      'PATCH'
    ),
    false
  );
});
test('does not confuse reads or other writes with the exact expected mutation', () => {
  for (const method of ['GET', 'POST', 'DELETE']) {
    assert.equal(
      isBrowserApiResponse(response(proxied, method), browser, api, 'PATCH'),
      false
    );
  }
});
test('preserves an exact endpoint query and rejects a missing or different query', () => {
  assert.equal(
    isBrowserApiResponse(
      response(proxied + '?unit_id=22'),
      browser,
      api + '?unit_id=22',
      'PATCH'
    ),
    true
  );
  assert.equal(
    isBrowserApiResponse(
      response(proxied),
      browser,
      api + '?unit_id=22',
      'PATCH'
    ),
    false
  );
  assert.equal(
    isBrowserApiResponse(
      response(proxied + '?unit_id=23'),
      browser,
      api + '?unit_id=22',
      'PATCH'
    ),
    false
  );
});
test('uses the owned browser scheme without retaining its page path or query', () => {
  assert.equal(
    isBrowserApiResponse(
      response(proxied.replace('http:', 'https:')),
      browser.replace('http:', 'https:'),
      api,
      'PATCH'
    ),
    true
  );
});
test('does not loosen response status checks, which remain the responsibility of the caller', () => {
  const found = response(proxied);
  found.status = () => 409;
  assert.equal(isBrowserApiResponse(found, browser, api, 'PATCH'), true);
  assert.equal(found.status(), 409);
});

test('binds the owned navigated tab while the unrelated parent remains about:blank', () => {
  const parent = { url: () => 'about:blank' };
  const owned = { url: () => browser };
  assert.throws(
    () => isBrowserApiResponse(response(proxied), parent.url(), api, 'PATCH'),
    TypeError
  );
  const bound = bindBrowserApiResponse(owned, 'http://127.0.0.1:5387');
  assert.equal(bound(response(proxied), new URL(api).pathname, 'PATCH'), true);
  assert.equal(bound(response(api), new URL(api).pathname, 'PATCH'), false);
});

test('bound observers retain exact account, method and preview origin checks', () => {
  const bound = bindBrowserApiResponse(
    { url: () => browser },
    'http://127.0.0.1:5387'
  );
  const path = new URL(api).pathname;
  assert.equal(
    bound(
      response(proxied.replace('accounts/91', 'accounts/92')),
      path,
      'PATCH'
    ),
    false
  );
  assert.equal(bound(response(proxied, 'GET'), path, 'PATCH'), false);
  assert.equal(
    bound(response(proxied.replace(':5386', ':5385')), path, 'PATCH'),
    false
  );
});

// Additional filtered-list regressions; all eleven existing cases remain above.
{
  const browser = 'http://127.0.0.1:5386/app/accounts/142/contact-center/ura';
  const endpoint =
    'http://127.0.0.1:5387/api/v1/accounts/142/jrc_contact_center/ivr_drafts';
  const response = (url, method = 'GET') => ({
    url: () => url,
    request: () => ({ method: () => method }),
  });

  test('filtered native GET matches the owned browser path and the exact decoded name', () => {
    const name = 'SYNTHETIC template desktop-light';
    const url = new URL(new URL(endpoint).pathname, browser);
    url.searchParams.set('q', name);
    url.searchParams.set('page', '1');
    url.searchParams.set('per_page', '20');
    const actual = response(url.href);
    // Reproduces the failed predicate: an exact URL without q cannot match this response.
    assert.equal(isBrowserApiResponse(actual, browser, endpoint, 'GET'), false);
    assert.equal(
      isBrowserApiPathResponse(actual, browser, endpoint, 'GET'),
      true
    );
    assert.equal(new URL(actual.url()).searchParams.get('q'), name);
  });

  for (const [label, url, method] of [
    [
      'another account',
      'http://127.0.0.1:5386/api/v1/accounts/143/jrc_contact_center/ivr_drafts',
      'GET',
    ],
    ['Rails request context instead of browser', endpoint, 'GET'],
    [
      'foreign origin',
      'https://example.invalid/api/v1/accounts/142/jrc_contact_center/ivr_drafts',
      'GET',
    ],
    [
      'record detail instead of list',
      'http://127.0.0.1:5386/api/v1/accounts/142/jrc_contact_center/ivr_drafts/45',
      'GET',
    ],
    [
      'write instead of list',
      'http://127.0.0.1:5386/api/v1/accounts/142/jrc_contact_center/ivr_drafts',
      'POST',
    ],
  ]) {
    test(`path matching rejects ${label}`, () => {
      assert.equal(
        isBrowserApiPathResponse(
          response(url, method),
          browser,
          endpoint,
          'GET'
        ),
        false
      );
    });
  }

  test('the existing exact matcher continues to require the whole query and method', () => {
    const expected = new URL(endpoint);
    expected.searchParams.set('q', 'reviewed');
    const actual = new URL(expected.pathname + expected.search, browser);
    assert.equal(
      isBrowserApiResponse(
        response(actual.href),
        browser,
        expected.href,
        'GET'
      ),
      true
    );
    actual.searchParams.set('q', 'different');
    assert.equal(
      isBrowserApiResponse(
        response(actual.href),
        browser,
        expected.href,
        'GET'
      ),
      false
    );
    assert.equal(
      isBrowserApiResponse(
        response(new URL(new URL(endpoint).pathname, browser).href, 'POST'),
        browser,
        endpoint,
        'GET'
      ),
      false
    );
  });
}


const { isNativeRecordingListResponse } = await import('./call-center-browser-api.mjs');
const nativePage = 'http://127.0.0.1:5386/app/accounts/11/contact-center/gravacoes?native_navigation=1';
const nativeList = 'http://127.0.0.1:5386/api/v1/accounts/11/jrc_contact_center/recordings?per_page=20&page=1';
const nativeResponse = (url = nativeList, method = 'GET') => ({
  url: () => url,
  request: () => ({ method: () => method }),
});

test('native recording readiness observes the exact owned browser list', () => {
  assert.equal(isNativeRecordingListResponse(nativeResponse(), nativePage, '11'), true);
});

test('native recording readiness rejects another account and a similar endpoint', () => {
  for (const url of [nativeList.replace('/11/', '/12/'), nativeList.replace('/recordings?', '/recordings_extra?')])
    assert.equal(isNativeRecordingListResponse(nativeResponse(url), nativePage, '11'), false);
});

test('native recording readiness keeps the complete current filters', () => {
  for (const field of ['from', 'to', 'q', 'contact_id', 'customer_company_id', 'attendant_id', 'team_id',
    'ticket_protocol', 'unit_id', 'queue_id', 'status', 'direction']) {
    const page = nativePage + '&recordings_' + field + '=SYNTHETIC';
    assert.equal(isNativeRecordingListResponse(nativeResponse(nativeList + '&' + field + '=SYNTHETIC'), page, '11'), true);
    assert.equal(isNativeRecordingListResponse(nativeResponse(), page, '11'), false);
    assert.equal(isNativeRecordingListResponse(nativeResponse(nativeList + '&' + field + '=other'), page, '11'), false);
  }
});

test('native recording readiness rejects duplicate query values', () => {
  assert.equal(isNativeRecordingListResponse(nativeResponse(nativeList + '&q=&q=other'), nativePage, '11'), false);
  assert.equal(isNativeRecordingListResponse(nativeResponse(), nativePage + '&recordings_q=&recordings_q=other', '11'), false);
});

test('native recording readiness distinguishes the list from the quality cohort', () => {
  const qualityPage = nativePage + '&recordings_mode=quality&recordings_sentiment=negativo';
  const quality = nativeList.replace('/recordings?', '/recordings/quality_report?') + '&sentiment=negativo';
  assert.equal(isNativeRecordingListResponse(nativeResponse(quality), qualityPage, '11'), true);
  assert.equal(isNativeRecordingListResponse(nativeResponse(), qualityPage, '11'), false);
  assert.equal(isNativeRecordingListResponse(nativeResponse(quality), nativePage, '11'), false);
  assert.equal(isNativeRecordingListResponse(nativeResponse(quality.replace('negativo', 'positivo')), qualityPage, '11'), false);
});

test('native recording readiness preserves pagination and fixed page size', () => {
  const page = nativePage + '&recordings_page=2';
  assert.equal(isNativeRecordingListResponse(nativeResponse(nativeList.replace('page=1', 'page=2')), page, '11'), true);
  assert.equal(isNativeRecordingListResponse(nativeResponse(), page, '11'), false);
  assert.equal(isNativeRecordingListResponse(nativeResponse(nativeList.replace('per_page=20', 'per_page=50')), nativePage, '11'), false);
});

test('native recording readiness rejects foreign origins, direct API probes and writes', () => {
  for (const url of [nativeList.replace(':5386/', ':5387/'), nativeList.replace('127.0.0.1', 'example.invalid')])
    assert.equal(isNativeRecordingListResponse(nativeResponse(url), nativePage, '11'), false);
  for (const method of ['POST', 'PUT', 'PATCH', 'DELETE', 'HEAD'])
    assert.equal(isNativeRecordingListResponse(nativeResponse(nativeList, method), nativePage, '11'), false);
});

test('native recording readiness never waits only for success and hides a denial', () => {
  const denied = { ...nativeResponse(), status: () => 401 };
  assert.equal(isNativeRecordingListResponse(denied, nativePage, '11'), true);
});

test('native recording readiness rejects malformed account selectors', () => {
  for (const account of [0, -1, '', '01', '11/12', null, [], {}])
    assert.equal(isNativeRecordingListResponse(nativeResponse(), nativePage, account), false);
});

const { isEndingRuleListResponse } = await import('./call-center-browser-api.mjs');
const endingPage = 'http://127.0.0.1:5386/app/accounts/11/contact-center/control-desk/closures';
const endingPath = '/api/v1/accounts/11/jrc_contact_center/acw_policy/ending_rules';
const endingList = 'http://127.0.0.1:5386' + endingPath + '?q=&status=all&page=1&per_page=10';

test('automation readiness matches the exact first list independently of query order', () => {
  assert.equal(isEndingRuleListResponse(nativeResponse(endingList), endingPage, 11), true);
  const reordered = 'http://127.0.0.1:5386' + endingPath + '?per_page=10&page=1&status=all&q=';
  assert.equal(isEndingRuleListResponse(nativeResponse(reordered), endingPage, 11), true);
});

test('automation readiness reproduces the former bare-URL mismatch without dropping query assertions', () => {
  const previous = bindBrowserApiResponse({ url: () => endingPage }, 'http://127.0.0.1:5387');
  assert.equal(previous(nativeResponse(endingList), endingPath, 'GET'), false);
  assert.equal(isEndingRuleListResponse(nativeResponse(endingList), endingPage, 11), true);
});

test('automation readiness rejects another page, size, search or status', () => {
  for (const url of [
    endingList.replace('page=1', 'page=2'),
    endingList.replace('per_page=10', 'per_page=1'),
    endingList.replace('q=&', 'q=SYNTHETIC&'),
    endingList.replace('status=all&', 'status=active&'),
    endingList.replace('status=all&', 'status=&'),
    'http://127.0.0.1:5386' + endingPath,
  ]) assert.equal(isEndingRuleListResponse(nativeResponse(url), endingPage, 11), false);
});

test('automation readiness never mistakes a rule-specific reload for its list', () => {
  for (const url of [endingList + '&rule_code=SYNTHETIC', endingList.replace('per_page=10', 'per_page=1') + '&rule_code=SYNTHETIC'])
    assert.equal(isEndingRuleListResponse(nativeResponse(url), endingPage, 11), false);
});

test('automation readiness preserves exact account origin endpoint and method', () => {
  for (const url of [endingList.replace('/11/', '/12/'), endingList.replace(':5386/', ':5387/'),
    endingList.replace('127.0.0.1', 'example.invalid'), endingList.replace('/ending_rules?', '/ending_rules_extra?')])
    assert.equal(isEndingRuleListResponse(nativeResponse(url), endingPage, 11), false);
  for (const method of ['POST', 'PATCH', 'PUT', 'DELETE', 'HEAD'])
    assert.equal(isEndingRuleListResponse(nativeResponse(endingList, method), endingPage, 11), false);
});

test('automation readiness rejects duplicate scope and pagination values', () => {
  for (const suffix of ['&q=', '&status=', '&page=1', '&per_page=10'])
    assert.equal(isEndingRuleListResponse(nativeResponse(endingList + suffix), endingPage, 11), false);
});

test('automation readiness observes a matching denial so the caller can reject its status', () => {
  assert.equal(isEndingRuleListResponse({ ...nativeResponse(endingList), status: () => 401 }, endingPage, 11), true);
});

test('automation readiness rejects malformed accounts and unowned browser origins', () => {
  for (const id of [null, [], {}, 0, -1, '01', '11/12'])
    assert.equal(isEndingRuleListResponse(nativeResponse(endingList), endingPage, id), false);
  assert.equal(isEndingRuleListResponse(nativeResponse(endingList), endingPage.replace('127.0.0.1', 'example.invalid'), 11), false);
});

test('automation readiness agrees with the actual native editor list producer', () => {
  const file = new URL('../../../../../app/javascript/dashboard/routes/dashboard/jrcContactCenter/composables/useEndingAutomationEditor.js', import.meta.url);
  const source = fs.readFileSync(file, 'utf8');
  const start = source.indexOf('const load = async');
  assert.ok(start >= 0, 'Native editor list loader must exist');
  const match = source.slice(start).match(/API\.endingRules\(account, \{[\s\S]*?per_page: (\d+),/);
  assert.ok(match, 'Actual native page-size contract must be read independently');
  const q = source.match(/const q = ref\('([^']*)'\)/);
  const status = source.match(/const status = ref\('([^']*)'\)/);
  const page = source.match(/const page = ref\((\d+)\)/);
  assert.ok(q && status && page, 'All actual native initial list values must be read independently');
  const actual = new URL(endingPath, endingPage);
  for (const [key, value] of Object.entries({ q: q[1], status: status[1], page: page[1], per_page: match[1] }))
    actual.searchParams.set(key, value);
  assert.equal(isEndingRuleListResponse(nativeResponse(actual.href), endingPage, 11), true);
});

test('clearing a quality segment must await the full unfiltered native cohort', () => {
  const page = nativePage + '&recordings_mode=quality';
  const quality = nativeList.replace('/recordings?', '/recordings/quality_report?');
  assert.equal(isNativeRecordingListResponse(nativeResponse(quality + '&sentiment=negativo'), page, '11'), false);
  assert.equal(isNativeRecordingListResponse(nativeResponse(quality.replace('page=1', 'page=2')), page, '11'), false);
  assert.equal(isNativeRecordingListResponse(nativeResponse(quality + '&sentiment='), page, '11'), true);
});

test('native sidebar quality navigation drops the previous search instead of accepting its stale result', () => {
  const page = nativePage + '&recordings_mode=quality';
  const quality = nativeList.replace('/recordings?', '/recordings/quality_report?');
  assert.equal(isNativeRecordingListResponse(nativeResponse(quality + '&q=SYNTHETIC'), page, '11'), false);
  assert.equal(isNativeRecordingListResponse(nativeResponse(quality), page, '11'), true);
  assert.equal(isNativeRecordingListResponse(nativeResponse(quality), nativePage, '11'), false);
});
