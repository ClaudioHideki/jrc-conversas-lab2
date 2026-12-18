import { verifyNativeNotificationHistory } from './call-center-notification-history-native.mjs';
import { verifyNativeRecordingTicket } from './call-center-recording-ticket-native.mjs';
import { verifyNativeManualRecordingTask } from './call-center-recording-manual-task-native.mjs';
import { verifyNativeRecordingPolicyDraft } from './call-center-recording-policy-draft-native.mjs';
import { verifyNativeRecordingRelationship } from './call-center-recording-relationship-native.mjs';
import { verifyNativeRecordingQualityReport } from './call-center-recording-quality-report-native.mjs';
import { test } from './cc-native-test.mjs';
import fs from 'node:fs';
import { verifyNativeQualityReview } from './call-center-quality-review-native.mjs';
import { verifyNativeRecordingHistory } from './call-center-recordings-native.mjs';
import { verifyNativeRecordingArchive } from './call-center-recording-archive-native.mjs';
import { verifyNativeTimedTranscript } from './call-center-timed-transcript-native.mjs';
import { verifyNativeRecordingCustomerLink } from './call-center-recording-customer-link-native.mjs';
import { verifyNativeRecordingPeopleFilters } from './call-center-recording-people-filters-native.mjs';

const session = JSON.parse(
  fs.readFileSync('/tmp/call-center-e2e-session.private', 'utf8')
);

test('native last-attendant and current queue-team filters preserve scoped lists quality CSV and independent authority', async ({
  page,
}, info) => {
  test.setTimeout(180000);
  const other = Object.entries(session.pause_targets).find(
    ([name]) => name !== info.project.name
  );
  if (!other)
    throw new Error('Independent synthetic recording account required');
  await verifyNativeRecordingPeopleFilters(
    page,
    info,
    session.pause_targets[info.project.name].recordings,
    other[1].recordings
  );
});

test('native own-extension recordings require current scoped authority and play actual isolated bytes', async ({
  page,
}, info) => {
  test.setTimeout(240000);
  await verifyNativeRecordingHistory(
    page,
    info,
    session.pause_targets[info.project.name].recordings
  );
  await verifyNativeRecordingArchive(
    page,
    info,
    session.pause_targets[info.project.name].recordings
  );
});

test('native human Nico correction preserves immutable source, reviewed conflicts and independent authority', async ({
  page,
}, info) => {
  test.setTimeout(300000);
  await verifyNativeQualityReview(
    page,
    info,
    session.pause_targets[info.project.name].recordings
  );
  await verifyNativeTimedTranscript(
    page,
    info,
    session.pause_targets[info.project.name].recordings
  );
});

test('native recording destinations persist authorized tasks tickets and customer navigation through existing forms', async ({ page }, info) => {
  test.setTimeout(300000);
  const target = session.pause_targets[info.project.name].recordings;
  // Independent UI journeys; no synthetic success responses or permission grants.
  await test.step('Native Project task, pending state and human-review independence', async () => {
    await verifyNativeManualRecordingTask(page, info, target);
  });
  await test.step('Native Service Desk ticket, customer records and original destination reloads', async () => {
    await verifyNativeRecordingTicket(page, info, target);
  });
});

test('native explicit customer linkage preserves source history, current authority and initial-link conflicts', async ({
  page,
}, info) => {
  test.setTimeout(180000);
  await verifyNativeRecordingCustomerLink(
    page,
    info,
    session.pause_targets[info.project.name].recordings
  );
});

test('native whole-period sentiment filters reuse real recording scopes, pagination, details and current profiles', async ({
  page,
}, info) => {
  test.setTimeout(180000);
  const other = Object.entries(session.pause_targets).find(
    ([name]) => name !== info.project.name
  );
  if (!other) throw new Error('Independent synthetic account required');
  await verifyNativeRecordingQualityReport(
    page,
    info,
    session.pause_targets[info.project.name].recordings,
    other[1].recordings.operator
  );
});

test('native reviewed recording creates one authorized Relationship activity through the reused form and workflow', async ({
  page,
}, info) => {
  test.setTimeout(180000);
  await verifyNativeRecordingRelationship(
    page,
    info,
    session.pause_targets[info.project.name].recordings
  );
});

test('native recording policy draft retains current unit authority, reviewed persistence and response-loss recovery without provider application', async ({
  page,
}, info) => {
  test.setTimeout(180000);
  await verifyNativeRecordingPolicyDraft(
    page,
    info,
    session.recording_policy_targets[info.project.name],
    session.unit_id
  );
});

test('native notification history retains persisted delivery native owner visibility and chronological identity after reload', async ({ page }, info) => {
  test.setTimeout(180000);
  const other = Object.entries(session.notification_history_targets).find(([name]) => name !== info.project.name);
  if (!other) throw new Error('Independent notification history account required');
  await verifyNativeNotificationHistory(page, info, session.notification_history_targets[info.project.name], other[1].operator);
});
