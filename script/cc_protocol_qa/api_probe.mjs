import fs from "node:fs";
import assert from "node:assert/strict";
assert.equal(process.platform, "linux");
assert.equal(process.env.GITHUB_ACTIONS, "true");
assert.equal(
  process.env.PRODUCT_SHA,
  "bccc5c25552ce0bffd5572a682e063320a086198",
);
const session = JSON.parse(
  fs.readFileSync("/tmp/call-center-e2e-session.private", "utf8"),
);
const outputs = [];
const target = session.pause_targets["desktop-light"].recordings;
const account = String(target.account_id);
const base = "/api/v1/accounts/" + account;
const get = async (path, query = {}) => {
  const url = new URL("http://127.0.0.1:5387" + path);
  for (const [k, v] of Object.entries(query))
    url.searchParams.set(k, String(v));
  const response = await fetch(url, {
    headers: target.operator,
    signal: AbortSignal.timeout(15000),
  });
  const body = await response.json();
  outputs.push({
    path,
    status: response.status,
    error:
      typeof body.error === "string"
        ? body.error.slice(0, 3000)
        : body.error?.message,
    code: body.code ?? body.error?.code,
    message:
      typeof body.message === "string"
        ? body.message.slice(0, 3000)
        : undefined,
    diagnostic_only: true,
  });
  return body;
};
try {
  const rows = await get(base + "/jrc_contact_center/recordings", {
    q: target.recordings.allowed.call_id,
  });
  const row = rows.items.find((r) => r.id === target.recordings.allowed.id);
  assert.ok(row);
  const context = await get(
    base + "/jrc_contact_center/call_sessions/" + row.call_session_id,
  );
  const contact = context.item.contact_id;
  assert.ok(contact);
  await get(base + "/customers/contacts/" + contact + "/timeline");
  const tickets = await get(
    base + "/jrc_contact_center/recordings/" + row.id + "/tickets",
  );
  if (tickets.items?.[0]) {
    const params = {
      ticket_protocol: "#" + tickets.items[0].id,
      customer_company_id: context.item.customer.contacts[0].company.id,
      page: 1,
      per_page: 20,
    };
    await get(base + "/jrc_contact_center/recordings", params);
    await get(base + "/jrc_contact_center/recordings/attendants", params);
  }
} catch (e) {
  outputs.push({
    error_name: e.name,
    message: String(e.message).slice(0, 500),
    diagnostic_only: true,
  });
}
const result = {
  source: process.env.PRODUCT_SHA,
  infrastructure: process.env.INFRASTRUCTURE_SHA,
  stage: "after_quality_case",
  synthetic: true,
  accepted: false,
  outputs,
};
fs.writeFileSync(
  "/tmp/call-center-protocol-api-after.json",
  JSON.stringify(result, null, 2) + "\n",
);
console.log(JSON.stringify(result));
