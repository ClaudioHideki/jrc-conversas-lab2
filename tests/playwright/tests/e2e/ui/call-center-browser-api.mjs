// Browser Axios uses the owned preview origin; APIRequestContext uses the separate Rails origin.
export const isBrowserApiPathResponse = (
  response,
  browserUrl,
  apiUrl,
  method
) => {
  const actual = new URL(response.url());
  const api = new URL(apiUrl);
  return (
    actual.origin === new URL(browserUrl).origin &&
    actual.pathname === api.pathname &&
    response.request().method() === method
  );
};

export const isBrowserApiResponse = (response, browserUrl, apiUrl, method) => {
  const api = new URL(apiUrl);
  const expected = new URL(
    api.pathname + api.search,
    new URL(browserUrl).origin
  );
  return (
    response.url() === expected.href && response.request().method() === method
  );
};

// Bind the actual owned tab, which may differ from an untouched about:blank parent fixture.
export const bindBrowserApiResponse =
  (page, apiOrigin) => (response, path, method) =>
    isBrowserApiResponse(
      response,
      page.url(),
      new URL(path, apiOrigin).href,
      method
    );

// Exact owned recording cohort used by native navigation/reload tests.
// Status and payload assertions stay with the caller; a 401 must be observed.
export const isNativeRecordingListResponse = (
  response,
  browserUrl,
  accountId
) => {
  const account = String(accountId);
  if (
    !['string', 'number'].includes(typeof accountId) ||
    !/^[1-9][0-9]*$/.test(account)
  )
    return false;
  const expected = new URL(browserUrl);
  const actual = new URL(response.url());
  if (
    !['http://127.0.0.1:5386', 'http://127.0.0.1:5387'].includes(
      expected.origin
    )
  )
    return false;
  const quality = expected.searchParams.get('recordings_mode') === 'quality';
  const fields = [
    'from',
    'to',
    'q',
    'contact_id',
    'customer_company_id',
    'attendant_id',
    'team_id',
    'ticket_protocol',
    'unit_id',
    'queue_id',
    'status',
    'direction',
  ];
  const page = expected.searchParams.get('recordings_page') || '1';
  return (
    actual.origin === expected.origin &&
    response.request().method() === 'GET' &&
    actual.pathname ===
      `/api/v1/accounts/${account}/jrc_contact_center/recordings${quality ? '/quality_report' : ''}` &&
    (actual.searchParams.get('page') || '1') === page &&
    actual.searchParams.get('per_page') === '20' &&
    fields.every(
      key =>
        actual.searchParams.getAll(key).length <= 1 &&
        expected.searchParams.getAll(`recordings_${key}`).length <= 1 &&
        (actual.searchParams.get(key) || '') ===
          (expected.searchParams.get(`recordings_${key}`) || '')
    ) &&
    (actual.searchParams.get('sentiment') || '') ===
      (quality ? expected.searchParams.get('recordings_sentiment') || '' : '')
  );
};

// Initial automation editor list, not its per-rule detail reload.
// Query order is irrelevant, but account, origin and initial first-page scope are exact.
export const isEndingRuleListResponse = (response, browserUrl, accountId) => {
  const account = String(accountId);
  if (
    !['string', 'number'].includes(typeof accountId) ||
    !/^[1-9][0-9]*$/.test(account)
  )
    return false;
  const browser = new URL(browserUrl);
  const actual = new URL(response.url());
  const query = actual.searchParams;
  const fields = ['q', 'status', 'page', 'per_page'];
  return (
    ['http://127.0.0.1:5386', 'http://127.0.0.1:5387'].includes(
      browser.origin
    ) &&
    actual.origin === browser.origin &&
    actual.pathname ===
      `/api/v1/accounts/${account}/jrc_contact_center/acw_policy/ending_rules` &&
    response.request().method() === 'GET' &&
    Array.from(query.keys()).every(key => fields.includes(key)) &&
    fields.every(key => query.getAll(key).length <= 1) &&
    (query.get('q') || '') === '' &&
    query.get('status') === 'all' &&
    query.get('page') === '1' &&
    query.get('per_page') === '10'
  );
};

// Register both real native reads before navigation; a cold route loads them in parallel.
// Observe denied responses too: the caller must verify status and the returned identity.
export function observeNativeCallContext(page, browserUrl, accountId, callId) {
  const origin = new URL(browserUrl).origin;
  if (!['http://127.0.0.1:5386', 'http://127.0.0.1:5387'].includes(origin))
    throw new TypeError('Expected the owned native browser origin');
  for (const id of [accountId, callId]) {
    if (
      !['string', 'number'].includes(typeof id) ||
      !/^[1-9][0-9]*$/.test(String(id))
    )
      throw new TypeError(
        'Expected an explicit native account and call identity'
      );
  }
  const root = `/api/v1/accounts/${accountId}/jrc_contact_center`;
  return Promise.all(
    [root + '/context', root + '/call_sessions/' + callId].map(path =>
      page.waitForResponse(response =>
        isBrowserApiResponse(
          response,
          browserUrl,
          new URL(path, origin).href,
          'GET'
        )
      )
    )
  );
}
