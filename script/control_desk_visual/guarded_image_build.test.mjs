import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { test } from 'node:test';
import {
  identity,
  PRODUCT_SHA,
  ownedBuilderId,
  verifyProof,
  previewGates,
  verifyResourceContract,
} from './guarded_image_build.mjs';

const source = PRODUCT_SHA;
const infrastructure = 'b'.repeat(40);
const env = {
  GITHUB_ACTIONS: 'true',
  RUNNER_ENVIRONMENT: 'github-hosted',
  GITHUB_REPOSITORY: 'ClaudioHideki/jrc-conversas-lab2',
  GITHUB_REPOSITORY_ID: '1402004925',
  GITHUB_REF: 'refs/heads/codex/control-desk-visual-image-ci-20261217',
  GITHUB_EVENT_NAME: 'workflow_dispatch',
  GITHUB_RUN_ATTEMPT: '1',
  GITHUB_RUN_ID: '100',
  GITHUB_SHA: infrastructure,
  EXPECTED_INFRA_SHA: infrastructure,
  SOURCE_SHA: source,
  JRC_CC_AUTHORIZED_IMAGE_SHA: source,
};

test('tool-only identity checks reject Windows, shared environments and unapproved sources before any command', () => {
  assert.equal(identity(env, 'linux').source, source);
  assert.throws(() => identity(env, 'win32'));
  for (const [key, value] of Object.entries({
    GITHUB_ACTIONS: 'false',
    RUNNER_ENVIRONMENT: 'self-hosted',
    GITHUB_REPOSITORY: 'other/repo',
    GITHUB_REPOSITORY_ID: '1',
    GITHUB_REF: 'refs/heads/main',
    GITHUB_EVENT_NAME: 'push',
    GITHUB_RUN_ATTEMPT: '2',
    GITHUB_RUN_ID: '',
    GITHUB_SHA: 'c'.repeat(40),
    EXPECTED_INFRA_SHA: 'c'.repeat(40),
    SOURCE_SHA: 'c'.repeat(40),
    JRC_CC_AUTHORIZED_IMAGE_SHA: '',
  }))
    assert.throws(() => identity({ ...env, [key]: value }, 'linux'), key);
});

test('image admission binds the exact independently verified proof bytes and complete inventory', () => {
  const proof = {
    source_sha: source,
    native_run: 50514925216,
    native_run_completed_successfully: true,
    native_and_browser_evidence_verified: true,
    blocked_originals: 5, original_passes: 0, independent_public_passes: 5,
    prior_run: 50163904530, retest_run: 50174007843,
    preview_only: true, browser_cases: 32, additional_layout_cases: 36, restricted_browser_cases: 16, privacy_cases: 16,
    schema_run: 50151648100, browser_run: 50515086450,
    artifact_sha256: 'dddbdf006b03ebc056a7139a135772455ed02fe48c8cb0ca7161b47e13880d62',
    schema_sha256: 'e600c71ecd6cdaa633bb2c1d97fa1b4e25cb573382b7977cefd31b6c03f85d30', browser_sha256: '7caafa7c4312d7fdf7e9a6782bc562ece3a33f675990f6d70ccfa00950f62848',
    all_gates: previewGates, tests: Object.fromEntries(previewGates.slice(0, 7).map(k => [k, 1])),
  };
  const check = value => {
    const raw = Buffer.from(JSON.stringify(value));
    return verifyProof(
      raw,
      createHash('sha256').update(raw).digest('hex'),
      source,
      '100'
    );
  };
  assert.equal(check(proof).native_run, 50514925216);
  for (const changes of [
    { source_sha: 'b'.repeat(40) },
    { native_run: 100 },
    { native_run: 0 },
    { native_run_completed_successfully: false },
    { native_and_browser_evidence_verified: false },
    { artifact_sha256: '' },
    { preview_only: false },
    { original_passes: 5 },
    { blocked_originals: 0 },
    { independent_public_passes: 4 },
    { prior_run: 0 }, { retest_run: 0 },
    { browser_cases: 31 }, { additional_layout_cases: 35 },
    { privacy_cases: 15 },
    { browser_run: 100 },
    { schema_run: 100 },
    { browser_sha256: '0'.repeat(64) },
    { schema_sha256: '' },
    { all_gates: previewGates.slice(1) },
    { tests: { ...proof.tests, 'core-rspec': 0 } },
  ])
    assert.throws(() => check({ ...proof, ...changes }));
  assert.throws(() =>
    verifyProof(
      Buffer.from(JSON.stringify(proof)),
      '0'.repeat(64),
      source,
      '100'
    )
  );
});

test('the shared resource contract cannot silently fall back to historical 5GiB or reduced reserves', () => {
  const limits = {
    startMemory: 8 * 1024 ** 3,
    startDisk: 3 * 1024 ** 3,
    reserveMemory: 750 * 1024 ** 2,
    reserveDisk: 750_000_000,
    heapMiB: 6144,
  };
  verifyResourceContract(limits);
  for (const [key, value] of Object.entries({
    startMemory: 5 * 1024 ** 3,
    startDisk: 1,
    reserveMemory: 1,
    reserveDisk: 1,
    heapMiB: 8192,
  })) {
    assert.throws(
      () => verifyResourceContract({ ...limits, [key]: value }),
      key
    );
  }
});

test('a changed, foreign or unidentified builder cannot be selected for interruption', () => {
  const expected = { Id: 'c'.repeat(64) };
  const name = 'buildx_buildkit_jrc-cc-image-100-10';
  const current = {
    Id: expected.Id,
    Name: '/' + name,
    Config: {
      Image:
        'mirror.gcr.io/moby/buildkit:v0.33.1@sha256:98cc6a3fc46220d00f8224ae483f3274fc874e9be8d7dd1e2e2c5481209228b5',
    },
  };
  assert.equal(ownedBuilderId(current, expected, name), expected.Id);
  for (const changes of [
    { Id: 'd'.repeat(64) },
    { Name: '/someone-else' },
    { Config: { Image: 'other/image' } },
  ]) {
    assert.throws(() =>
      ownedBuilderId({ ...current, ...changes }, expected, name)
    );
  }
  assert.throws(() => ownedBuilderId({ ...current, Id: undefined }, {}, name));
});
