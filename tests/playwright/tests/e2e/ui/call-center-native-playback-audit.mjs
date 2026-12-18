// Only the selected recording's native audit is a permitted write here.
// Browser requests use the owned preview proxy, just like call-center-browser-api.
// Its body and current permissions remain validated by the real Rails API.
export function isNativePlaybackAudit(url, method, account, recording) {
  return (
    method === 'POST' &&
    url.origin === 'http://127.0.0.1:5386' &&
    !url.username &&
    !url.password &&
    !url.search &&
    !url.hash &&
    url.pathname ===
      '/api/v1/accounts/' +
        account +
        '/jrc_contact_center/recordings/' +
        recording +
        '/reproduce'
  );
}
