// Compare actual findings against immutable approved source; do not suppress any rule or new warning.
import assert from "node:assert/strict";
import { createRequire } from "node:module";
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import { createHash } from "node:crypto";

const root = process.env.JRC_QA_PRODUCT;
const infra = process.env.JRC_QA_INFRASTRUCTURE;
const base = "3c25e85dbfcf5f9647621e4d3efae7dc0ec8ecf6";
const manifest = JSON.parse(
  fs.readFileSync(path.join(infra, "script/cc_protocol_qa/overlay.json")),
);
assert.equal(manifest.product_sha, base);
const digest = (bytes) => createHash("sha256").update(bytes).digest("hex");
for (const file of [
  ".eslintrc.js",
  ".prettierrc",
  "package.json",
  "pnpm-lock.yaml",
]) {
  assert.equal(
    digest(fs.readFileSync(path.join(root, file))),
    digest(execFileSync("git", ["show", `${base}:${file}`], { cwd: root })),
  );
}
const require = createRequire(path.join(root, "package.json"));
const { ESLint } = require("eslint");
const eslint = new ESLint({ cwd: root, fix: false });
const files = Object.keys(manifest.files).filter((file) =>
  /\.(js|vue)$/.test(file),
);
assert.equal(files.length, 27);
assert.deepEqual([...files].sort(), ["app/javascript/dashboard/api/jrcAi.js","app/javascript/dashboard/api/specs/jrcAiSpeechIdentity.spec.js","app/javascript/dashboard/components-next/Calls/CallRecordingPlayer.vue","app/javascript/dashboard/i18n/locale/en/index.js","app/javascript/dashboard/i18n/locale/pt_BR/index.js","app/javascript/dashboard/routes/dashboard/jrcAI/JrcAiSettingsPage.vue","app/javascript/dashboard/routes/dashboard/jrcAI/ProviderSpeechConfiguration.spec.js","app/javascript/dashboard/routes/dashboard/jrcAI/ProviderSpeechConfiguration.vue","app/javascript/dashboard/routes/dashboard/jrcAI/specs/JrcAiSettingsPage.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/IvrDraftEditor.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/IvrFlowEditor.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/IvrFlowEditor.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PauseCatalogEditor.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PauseCatalogEditor.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecordingAnalysis.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecordingAnalysis.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecordingDetailsDialog.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecordingDetailsDialog.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecordingTranscript.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecordingTranscript.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/ScopedNativeRecordingPlayer.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/TeamQueuePolicies.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/TeamQueuePolicies.vue","app/javascript/dashboard/routes/dashboard/jrcContactCenter/composables/recordingTranscriptTiming.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/helpers/ivrTemplates.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/helpers/ivrTemplates.spec.js","tests/playwright/fixtures/call-center-native/main.js"]);
const findings = (messages) => {
  const counts = new Map();
  for (const { ruleId, message, severity } of messages) {
    const key = JSON.stringify([ruleId, message, severity]);
    counts.set(key, (counts.get(key) || 0) + 1);
  }
  return counts;
};
const rows = [];
const failures = [];
for (const relative of files) {
  const filePath = path.join(root, relative);
  const content = fs.readFileSync(filePath);
  assert.equal(digest(content), manifest.files[relative].candidate_sha256);
  const [candidate] = await eslint.lintText(content.toString(), { filePath });
  let baseline = { messages: [] };
  if (manifest.files[relative].base_sha256) {
    const previous = execFileSync("git", ["show", `${base}:${relative}`], {
      cwd: root,
    });
    assert.equal(digest(previous), manifest.files[relative].base_sha256);
    [baseline] = await eslint.lintText(previous.toString(), { filePath });
  }
  let verified = true;
  try {
    assert.equal(
      candidate.errorCount,
      0,
      JSON.stringify({
        relative,
        errors: candidate.messages.filter((row) => row.severity === 2).map(({ ruleId, message, line }) => ({ ruleId, message, line })),
      }),
    );
    const before = findings(
      baseline.messages.filter((row) => row.severity === 1),
    );
    const warnings = findings(
      candidate.messages.filter((row) => row.severity === 1),
    );
    for (const [key, count] of warnings)
      assert.ok(
        count <= (before.get(key) || 0),
        `${relative}: new warning ${key}`,
      );
  } catch (error) {
    verified = false;
    failures.push({ relative, message: error.message });
  }
  rows.push({
    path: relative,
    errors: candidate.errorCount,
    inherited_warnings: candidate.warningCount,
    new_warnings: verified ? 0 : null,
    checks_verified: verified,
  });
}
fs.writeFileSync(
  "/tmp/call-center-template-eslint.json",
  JSON.stringify({ base, rules_unchanged: true, files: rows, failures }, null, 2) + "\n",
);
assert.equal(failures.length, 0, JSON.stringify(failures));
console.log(
  JSON.stringify({
    checked: rows.length,
    errors: 0,
    new_warnings: 0,
    inherited_warnings: rows.reduce(
      (sum, row) => sum + row.inherited_warnings,
      0,
    ),
  }),
);
