<script setup>
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import API from 'dashboard/api/jrcContactCenter';
import Button from 'dashboard/components-next/button/Button.vue';
import RecordingPolicyCriteriaPicker from './RecordingPolicyCriteriaPicker.vue';
import {
  checkedPolicySetResponse,
  editablePolicySet,
  newRecordingPolicy,
  policySetPayload,
  samePolicySet,
  wholeUnitPolicy,
  upgradeClientCompanyCriteria,
} from './recordingPolicySet';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  unitId: { type: String, required: true },
  unitName: { type: String, required: true },
  revision: { type: String, required: true },
  initialDraft: { type: Object, default: null },
  companyAllowed: { type: Boolean, default: false },
});
const emit = defineEmits(['saved', 'close', 'denied']);
const { t } = useI18n();
const labels = computed(() => ({
  COMPANIES: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.COMPANIES'),
  ENABLE_COMPANIES: t(
    'JRC_CONTACT_CENTER.RECORDING_POLICY_SET.ENABLE_COMPANIES'
  ),
  COMPANY_ACCESS_REQUIRED: t(
    'JRC_CONTACT_CENTER.RECORDING_POLICY_SET.COMPANY_ACCESS_REQUIRED'
  ),
  COMPANY_HELP: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.COMPANY_HELP'),
  OPEN: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.OPEN'),
  SUMMARY: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.SUMMARY'),
  PROVIDER_PENDING: t(
    'JRC_CONTACT_CENTER.RECORDING_POLICY_SET.PROVIDER_PENDING'
  ),
  NAME: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.NAME'),
  PRIORITY: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.PRIORITY'),
  PRIORITY_HELP: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.PRIORITY_HELP'),
  ACTIVE_LOCAL: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.ACTIVE_LOCAL'),
  INACTIVE_LOCAL: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.INACTIVE_LOCAL'),
  MODE: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.MODE'),
  SELECT: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.SELECT'),
  AUTOMATIC: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.AUTOMATIC'),
  ON_DEMAND: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.ON_DEMAND'),
  QUEUES: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.QUEUES'),
  TEAMS: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.TEAMS'),
  CATEGORY_OR: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.CATEGORY_OR'),
  SEARCH: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.SEARCH'),
  LOADING: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.LOADING'),
  CATALOG_ERROR: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.CATALOG_ERROR'),
  INELIGIBLE: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.INELIGIBLE'),
  SELECTED: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.SELECTED'),
  REFERENCE: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.REFERENCE'),
  REMOVE: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.REMOVE'),
  PREVIOUS: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.PREVIOUS'),
  NEXT: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.NEXT'),
  CONFIRM_WHOLE_UNIT: t(
    'JRC_CONTACT_CENTER.RECORDING_POLICY_SET.CONFIRM_WHOLE_UNIT'
  ),
  NOTICE: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.NOTICE'),
  RETENTION: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.RETENTION'),
  RETENTION_HELP: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.RETENTION_HELP'),
  REMOVE_POLICY: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.REMOVE_POLICY'),
  CONFIRM_REMOVE: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.CONFIRM_REMOVE'),
  CONFIRM: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.CONFIRM'),
  CANCEL: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.CANCEL'),
  ADD: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.ADD'),
  PREVIEW_HELP: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.PREVIEW_HELP'),
  REQUIRED: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.REQUIRED'),
  REVIEWED: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.REVIEWED'),
  SELECTED_POLICY: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.SELECTED_POLICY'),
  NO_MATCH: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.NO_MATCH'),
  LOCAL_ONLY: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.LOCAL_ONLY'),
  CLOSE: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.CLOSE'),
  REVIEW: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.REVIEW'),
  SAVE: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.SAVE'),
  CONFIRM_CLOSE: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.CONFIRM_CLOSE'),
  PRIORITY_CONFLICT: t(
    'JRC_CONTACT_CENTER.RECORDING_POLICY_SET.PRIORITY_CONFLICT'
  ),
  STALE: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.STALE'),
  FAILED: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.FAILED'),
  UNKNOWN_RESULT: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.UNKNOWN_RESULT'),
  SAVED: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.SAVED'),
  SEPARATOR: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.SEPARATOR'),
}));
const text = key => labels.value[key];
const draft = ref(editablePolicySet(props.initialDraft));
if (![3, 4].includes(props.initialDraft?.schema_version))
  draft.value.policies.push(newRecordingPolicy(props.initialDraft));
const review = ref(null);
const error = ref('');
const busy = ref(false);
const unknownResult = ref(false);
const saved = ref(false);
const closing = ref(false);
const removing = ref('');
const previewQueue = ref('');
const previewCompany = ref('');
let generation = 0;
let request;
const payload = computed(() => {
  try {
    const value = policySetPayload(draft.value);
    if (new TextEncoder().encode(JSON.stringify(value)).length > 14000)
      return null;
    return value;
  } catch {
    return null;
  }
});
const canReview = computed(
  () => payload.value && !busy.value && !unknownResult.value
);
const canSave = computed(
  () =>
    canReview.value &&
    review.value &&
    samePolicySet(review.value.payload, payload.value)
);
const invalidate = () => {
  review.value = null;
  saved.value = false;
};
watch(draft, invalidate, { deep: true, flush: 'sync' });
watch(previewQueue, invalidate, { flush: 'sync' });
watch(previewCompany, invalidate, { flush: 'sync' });
const changedCriteria = (row, category, values) => {
  row.whole_unit_confirmed = false;
  row.criteria[category] = values;
};
const fail = failure => {
  if ([401, 403, 404].includes(failure?.response?.status)) {
    emit('denied');
    return;
  }
  const code = failure?.response?.data?.error;
  if (code === 'recording_policy_priority_conflict')
    error.value = 'PRIORITY_CONFLICT';
  else if (code === 'recording_policy_catalog_unavailable')
    error.value = 'PROVIDER_PENDING';
  else if ([409, 428].includes(failure?.response?.status))
    error.value = 'STALE';
  else error.value = 'FAILED';
};
const prepare = async () => {
  if (!canReview.value) return;
  generation += 1;
  const current = generation;
  const proposed = JSON.parse(JSON.stringify(payload.value));
  const selectedQueue = previewQueue.value;
  const selectedCompany = previewCompany.value;
  busy.value = true;
  error.value = '';
  review.value = null;
  request?.abort();
  request = new AbortController();
  try {
    const response = await API.reviewRecordingPolicySet(
      props.accountId,
      props.unitId,
      {
        recording_policy_draft: proposed,
        expected_revision: props.revision,
        preview_queue_id: selectedQueue || null,
        preview_company_id: selectedCompany || null,
      },
      { signal: request.signal }
    );
    if (current !== generation) return;
    const data = checkedPolicySetResponse(
      response.data,
      props.accountId,
      props.unitId,
      proposed
    );
    if (
      data.persisted !== false ||
      data.revision !== props.revision ||
      !/^[a-f0-9]{64}$/.test(data.expected_context) ||
      data.summary?.priority_order !== 'lower_first' ||
      data.summary?.priority_ties !== 'blocked' ||
      data.summary?.between_categories !== 'AND' ||
      data.summary?.within_category !== 'OR' ||
      data.summary?.unit_id !== props.unitId ||
      !samePolicySet(proposed, payload.value) ||
      selectedQueue !== previewQueue.value ||
      selectedCompany !== previewCompany.value
    ) {
      throw new Error('Invalid native policy review');
    }
    if (
      (selectedQueue || selectedCompany) &&
      (data.selection?.applied !== false ||
        data.selection?.provider_state !== 'not_verified')
    ) {
      throw new Error('Invalid local policy preview');
    }
    review.value = {
      payload: proposed,
      token: data.expected_context,
      selection: data.selection,
    };
  } catch (failure) {
    if (current === generation) fail(failure);
  } finally {
    if (current === generation) busy.value = false;
  }
};
const save = async () => {
  if (!canSave.value) return;
  generation += 1;
  const current = generation;
  const prepared = JSON.parse(JSON.stringify(review.value));
  busy.value = true;
  error.value = '';
  try {
    const response = await API.saveRecordingPolicySet(
      props.accountId,
      props.unitId,
      {
        recording_policy_draft: prepared.payload,
        expected_revision: props.revision,
        expected_context: prepared.token,
      }
    );
    if (current !== generation) return;
    const data = checkedPolicySetResponse(
      response.data,
      props.accountId,
      props.unitId,
      prepared.payload
    );
    draft.value = editablePolicySet(data.draft);
    review.value = null;
    saved.value = true;
    emit('saved', data);
  } catch (failure) {
    if (current !== generation) return;
    review.value = null;
    const status = failure?.response?.status;
    unknownResult.value = ![401, 403, 404, 409, 422, 428].includes(status);
    fail(failure);
    if (unknownResult.value) error.value = 'UNKNOWN_RESULT';
  } finally {
    if (current === generation) busy.value = false;
  }
};
onBeforeUnmount(() => {
  generation += 1;
  request?.abort();
});
</script>

<template>
  <section class="min-w-0 space-y-4" data-recording-policy-set>
    <p class="break-words rounded-lg bg-n-blue-2 p-3 text-n-slate-11">
      {{ text('SUMMARY') }} {{ unitName }}
    </p>
    <p class="break-words text-n-slate-11">{{ text('PROVIDER_PENDING') }}</p>
    <p v-if="error" role="alert" class="break-words text-n-ruby-11">
      {{ text(error) }}
    </p>
    <p v-if="saved" role="status" class="text-n-teal-11">{{ text('SAVED') }}</p>
    <Button
      v-if="draft.schema_version === 3"
      type="button"
      variant="faded"
      :label="text('ENABLE_COMPANIES')"
      :disabled="!companyAllowed || busy || unknownResult"
      data-enable-policy-companies
      @click="draft = upgradeClientCompanyCriteria(draft)"
    />
    <p v-if="!companyAllowed" class="break-words text-n-slate-11">
      {{ text('COMPANY_ACCESS_REQUIRED') }}
    </p>
    <fieldset :disabled="busy || unknownResult" class="min-w-0 space-y-4">
      <article
        v-for="row in draft.policies"
        :key="row.id"
        class="min-w-0 space-y-3 rounded-lg border border-n-weak p-3"
        :data-recording-policy-id="row.id"
      >
        <div class="grid min-w-0 grid-cols-1 gap-3 sm:grid-cols-2">
          <label class="block min-w-0">
            <span class="block">{{ text('NAME') }}</span>
            <input
              v-model="row.name"
              data-policy-name
              maxlength="160"
              class="mt-1 w-full min-w-0"
            />
          </label>
          <label class="block min-w-0">
            <span class="block">{{ text('PRIORITY') }}</span>
            <input
              v-model="row.priority"
              data-policy-priority
              type="text"
              inputmode="numeric"
              class="mt-1 w-full min-w-0"
            />
          </label>
        </div>
        <p class="break-words text-n-slate-11">{{ text('PRIORITY_HELP') }}</p>
        <label class="flex items-start gap-2">
          <input v-model="row.active" data-policy-active type="checkbox" />
          <span>{{ text('ACTIVE_LOCAL') }}</span>
        </label>
        <label class="block min-w-0">
          <span class="block">{{ text('MODE') }}</span>
          <select
            v-model="row.mode"
            data-policy-mode
            class="mt-1 w-full min-w-0"
          >
            <option value="">{{ text('SELECT') }}</option>
            <option value="automatic">{{ text('AUTOMATIC') }}</option>
            <option value="on_demand">{{ text('ON_DEMAND') }}</option>
          </select>
        </label>
        <div class="grid min-w-0 grid-cols-1 gap-3 lg:grid-cols-2">
          <RecordingPolicyCriteriaPicker
            v-for="category in ['queue_ids', 'team_ids']"
            :key="category"
            :account-id="accountId"
            :unit-id="unitId"
            :category="category"
            :selected="row.criteria[category]"
            :disabled="busy || unknownResult"
            @update:selected="changedCriteria(row, category, $event)"
            @denied="emit('denied')"
          />
        </div>
        <RecordingPolicyCriteriaPicker
          v-if="draft.schema_version === 4 && companyAllowed"
          :account-id="accountId"
          :unit-id="unitId"
          category="company_ids"
          :selected="row.criteria.company_ids"
          :disabled="busy || unknownResult"
          @update:selected="changedCriteria(row, 'company_ids', $event)"
          @denied="emit('denied')"
        />
        <label v-if="wholeUnitPolicy(row)" class="flex items-start gap-2">
          <input
            v-model="row.whole_unit_confirmed"
            data-policy-confirm-unit
            type="checkbox"
          />
          <span>{{ text('CONFIRM_WHOLE_UNIT') }} {{ unitName }}</span>
        </label>
        <label class="block min-w-0">
          <span class="block">{{ text('NOTICE') }}</span>
          <textarea
            v-model="row.notice"
            maxlength="1000"
            rows="3"
            class="mt-1 w-full min-w-0"
          />
        </label>
        <label class="block min-w-0">
          <span class="block">{{ text('RETENTION') }}</span>
          <input
            v-model="row.retention_days"
            type="text"
            inputmode="numeric"
            class="mt-1 w-full min-w-0"
          />
          <span class="block break-words text-n-slate-11">{{
            text('RETENTION_HELP')
          }}</span>
        </label>
        <Button
          type="button"
          variant="faded"
          :label="text('REMOVE_POLICY')"
          @click="removing = row.id"
        />
        <div
          v-if="removing === row.id"
          class="space-y-2 rounded-lg border border-n-amber-6 p-3"
        >
          <p>{{ text('CONFIRM_REMOVE') }}</p>
          <div class="flex flex-wrap gap-2">
            <Button
              type="button"
              :label="text('CONFIRM')"
              @click="
                draft.policies = draft.policies.filter(
                  value => value.id !== row.id
                );
                removing = '';
              "
            />
            <Button
              type="button"
              variant="faded"
              :label="text('CANCEL')"
              @click="removing = ''"
            />
          </div>
        </div>
      </article>
      <Button
        type="button"
        variant="faded"
        :label="text('ADD')"
        @click="
          draft.policies.push(newRecordingPolicy(null, draft.schema_version))
        "
      />
      <RecordingPolicyCriteriaPicker
        :account-id="accountId"
        :unit-id="unitId"
        category="queue_ids"
        data-recording-policy-preview
        :selected="previewQueue ? [previewQueue] : []"
        :disabled="busy || unknownResult"
        @update:selected="previewQueue = $event.at(-1) || ''"
        @denied="emit('denied')"
      />
      <RecordingPolicyCriteriaPicker
        v-if="draft.schema_version === 4 && companyAllowed"
        :account-id="accountId"
        :unit-id="unitId"
        category="company_ids"
        :selected="previewCompany ? [previewCompany] : []"
        :disabled="busy || unknownResult"
        data-recording-policy-preview-company
        @update:selected="previewCompany = $event.at(-1) || ''"
        @denied="emit('denied')"
      />
      <p class="break-words text-n-slate-11">{{ text('PREVIEW_HELP') }}</p>
    </fieldset>
    <p v-if="!payload" class="break-words text-n-slate-11">
      {{ text('REQUIRED') }}
    </p>
    <section
      v-if="review"
      class="min-w-0 space-y-2 rounded-lg border border-n-teal-6 p-3"
      data-recording-policy-set-review
    >
      <h4 class="font-medium">{{ text('REVIEWED') }}</h4>
      <ul class="list-inside list-disc">
        <li
          v-for="row in review.payload.policies"
          :key="row.id"
          class="break-words"
        >
          {{ row.name }} {{ text('SEPARATOR') }} {{ text('PRIORITY') }}
          {{ row.priority }} {{ text('SEPARATOR') }}
          {{ text(row.active ? 'ACTIVE_LOCAL' : 'INACTIVE_LOCAL') }}
        </li>
      </ul>
      <p v-if="review.selection" class="break-words">
        {{ text('SELECTED_POLICY') }}
        {{
          review.payload.policies.find(
            row => row.id === review.selection.selected_policy_id
          )?.name || text('NO_MATCH')
        }}
      </p>
      <p>{{ text('LOCAL_ONLY') }}</p>
    </section>
    <div class="flex flex-wrap gap-2">
      <Button
        type="button"
        variant="faded"
        :label="text('CLOSE')"
        :disabled="busy"
        @click="closing = true"
      />
      <Button
        type="button"
        variant="faded"
        data-review-policy-set
        :label="text('REVIEW')"
        :disabled="!canReview"
        :is-loading="busy"
        @click="prepare"
      />
      <Button
        type="button"
        data-save-policy-set
        :label="text('SAVE')"
        :disabled="!canSave"
        @click="save"
      />
    </div>
    <div
      v-if="closing"
      class="space-y-2 rounded-lg border border-n-amber-6 p-3"
    >
      <p>{{ text('CONFIRM_CLOSE') }}</p>
      <div class="flex flex-wrap gap-2">
        <Button type="button" :label="text('CONFIRM')" @click="emit('close')" />
        <Button
          type="button"
          variant="faded"
          :label="text('CANCEL')"
          @click="closing = false"
        />
      </div>
    </div>
  </section>
</template>
