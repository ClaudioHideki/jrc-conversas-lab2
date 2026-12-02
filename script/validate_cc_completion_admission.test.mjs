import assert from 'node:assert/strict';
import { test } from 'node:test';
import { readFileSync } from 'node:fs';
import {
  reviewedMigrations, pauseApprovalMigrationPath, pauseApprovalSqlSources,
  endingConfirmationMigrationPath, endingConfirmationSources,
  endingActionScopeMigrationPath, endingActionScopeSources,
  endingActionVersionMigrationPath, endingActionVersionSources,
  nicoDispatchIntentMigrationPath, teamQueueMigrationPin, recordingShareMigrationPin,
  verifyRecordingTaskMigrations, verifyTeamQueueMigrations, verifyRecordingShareMigrations,
  endingNotificationPins, verifyEndingNotificationMigrations,
} from './validate_cc_access_migration.mjs';
import { sourcePins as origin } from './validate_cc_ending_origin_migration.mjs';
import { sourcePins as readiness } from './validate_cc_ending_readiness_migration.mjs';
import { sourcePins as execution } from './validate_cc_ending_execution_migration.mjs';
import { sourcePins as attempt } from './validate_cc_ending_attempt_migration.mjs';
import { sourcePins as typed } from './validate_cc_typed_destination_migration.mjs';
import { sourcePins as quality } from './validate_cc_quality_review_migration.mjs';
import { sourcePins as task } from './validate_cc_recording_task_migration.mjs';

const schema = 'ActiveRecord::Schema[7.1].define(version: 2026_11_16_190000) do\nend';
const historicalPaths = [...Object.keys(reviewedMigrations), pauseApprovalMigrationPath,
  endingConfirmationMigrationPath, endingActionScopeMigrationPath, endingActionVersionMigrationPath,
  ...[pauseApprovalSqlSources, endingConfirmationSources, endingActionScopeSources, endingActionVersionSources]
    .flatMap(sources => Object.keys(sources).filter(path => path.startsWith('db/'))),
  ...[origin, readiness, execution, attempt, typed, quality, task].flatMap(pins => [pins.migration.path, pins.sql.path]),
  nicoDispatchIntentMigrationPath];
const read = path => readFileSync(new URL('../' + path, import.meta.url));
const teamPaths = [...historicalPaths, teamQueueMigrationPin.path];
const paths = [...teamPaths, recordingShareMigrationPin.path];
const changes = paths.map(path => `A\t${path}`).join('\n');

test('admits exactly M25 while the unchanged M24 verifier refuses the additional source', () => {
  const teamChanges = teamPaths.map(path => `A\t${path}`).join('\n');
  assert.throws(() => verifyRecordingTaskMigrations(teamChanges, read, schema));
  assert.equal(verifyTeamQueueMigrations(teamChanges, read, schema).migrationCount, 25);
  assert.equal(verifyTeamQueueMigrations(teamChanges.split('\n').reverse().join('\n'), read, schema).migrationCount, 25);
});

test('admits exactly M26 while M25 still refuses the subsequent share expansion', () => {
  assert.throws(() => verifyTeamQueueMigrations(changes, read, schema));
  assert.equal(verifyRecordingShareMigrations(changes, read, schema).migrationCount, 26);
  assert.equal(verifyRecordingShareMigrations(changes.split('\n').reverse().join('\n'), read, schema).migrationCount, 26);
});

for (const missing of paths) {
  test(`refuses omitted historical or completion source ${missing}`, () => {
    const incomplete = paths.filter(path => path !== missing).map(path => `A\t${path}`).join('\n');
    assert.throws(() => verifyRecordingShareMigrations(incomplete, read, schema));
  });
}

const transitive = [origin, readiness, execution, attempt, typed, quality, task].map(pins => pins.receipt.path);
for (const changed of [...paths, ...transitive]) {
  test(`retains the exact historical or completion source identity ${changed}`, () => {
    const altered = path => path === changed ? Buffer.concat([read(path), Buffer.from('\n')]) : read(path);
    assert.throws(() => verifyRecordingShareMigrations(changes, altered, schema));
  });
}

for (const extra of [`A\t${teamQueueMigrationPin.path}`, `M\t${teamQueueMigrationPin.path}`,
  `A\t${recordingShareMigrationPin.path}`, `M\t${recordingShareMigrationPin.path}`,
  'M\tdb/schema.rb', `M\t${task.migration.path}`, 'D\tdb/migrate/20260101000000_history.rb',
  'A\tdb/migrate/20261130150001_unreviewed.rb', 'A\tdb/functions/unreviewed.sql']) {
  test(`rejects unknown, duplicate or modified migration input ${extra}`, () => {
    assert.throws(() => verifyRecordingShareMigrations(changes + '\n' + extra, read, schema));
  });
}

for (const pin of [teamQueueMigrationPin, recordingShareMigrationPin]) {
  test(`refuses non-byte, empty or over-bound completion source ${pin.path}`, () => {
    for (const value of [undefined, null, '', Buffer.alloc(0), Buffer.alloc(400001), read(pin.path).toString()]) {
      const altered = path => path === pin.path ? value : read(path);
      assert.throws(() => verifyRecordingShareMigrations(changes, altered, schema));
    }
  });
}

test('preserves the original forward timestamp barrier', () => {
  assert.throws(() => verifyRecordingShareMigrations(changes, read, schema.replace('2026_11_16_190000', '2026_11_30_160000')));
});

test('the committed-diff CLI uses the complete outer verifier and makes no native acceptance claim', () => {
  const source = read('script/validate_cc_access_migration.mjs').toString('utf8');
  assert.match(source, /const result = verifyEndingNotificationMigrations\(changes, readFileSync, schema\)/);
  assert.match(source, /endingNotificationPins.migration, verifyRecordingShareMigrations/);
  assert.match(source, /static_only: true, native_schema_or_execution_accepted: false/);
});

const notificationPaths = Object.values(endingNotificationPins).map(pin => pin.path);
const notificationChanges = [...paths, ...notificationPaths].map(path => `A\t${path}`).join('\n');

test('admits prospective M27 only with the complete unchanged M1-M26 chain', () => {
  assert.throws(() => verifyRecordingShareMigrations(notificationChanges, read, schema));
  assert.equal(verifyEndingNotificationMigrations(notificationChanges, read, schema).migrationCount, 27);
  assert.equal(verifyEndingNotificationMigrations(notificationChanges.split('\n').reverse().join('\n'), read, schema).migrationCount, 27);
});

for (const path of notificationPaths) {
  test(`refuses missing or duplicate prospective notification source ${path}`, () => {
    assert.throws(() => verifyEndingNotificationMigrations(
      notificationChanges.split('\n').filter(row => row !== `A\t${path}`).join('\n'), read, schema));
    assert.throws(() => verifyEndingNotificationMigrations(notificationChanges + `\nA\t${path}`, read, schema));
  });
  test(`refuses altered prospective notification source ${path}`, () => {
    assert.throws(() => verifyEndingNotificationMigrations(notificationChanges,
      current => current === path ? Buffer.concat([read(current), Buffer.from('\n# divergent')]) : read(current), schema));
  });
}

test('M27 still rejects unknown retroactive migrations and historical mutations', () => {
  assert.throws(() => verifyEndingNotificationMigrations(notificationChanges + '\nA\tdb/migrate/20261116000000_unknown.rb', read, schema));
  const historical = teamQueueMigrationPin.path;
  assert.throws(() => verifyEndingNotificationMigrations(notificationChanges,
    path => path === historical ? Buffer.concat([read(path), Buffer.from('\n# altered')]) : read(path), schema));
});
