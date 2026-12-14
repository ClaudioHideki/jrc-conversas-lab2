/* global axios */

const base = accountId => {
  const value = String(accountId);
  if (
    !/^[1-9]\d*$/.test(value) ||
    /[^0-9]/.test(value) ||
    !Number.isSafeInteger(Number(value))
  ) {
    throw new Error('Invalid account context');
  }
  return `/api/v1/accounts/${value}/jrc_contact_center`;
};

const recordIdentity = id => {
  const value = String(id);
  if (typeof id === 'number' && !Number.isSafeInteger(id))
    throw new Error('Invalid local record identity');
  if (
    !/^[1-9]\d{0,18}$/.test(value) ||
    /[^0-9]/.test(value) ||
    (value.length === 19 && value > '9223372036854775807')
  )
    throw new Error('Invalid local record identity');
  return value;
};
const ivrPath = (accountId, id) =>
  `${base(accountId)}/ivr_drafts/${recordIdentity(id)}`;
const audioInspectionPath = (accountId, assetId, versionId) =>
  `${base(accountId)}/audio_assets/${recordIdentity(assetId)}/versions/${recordIdentity(versionId)}/inspections`;
const ivrRevision = revision => {
  if (!Number.isInteger(revision) || revision < 1 || revision > 2147483647)
    throw new Error('Invalid local IVR revision');
  return revision;
};

const calendarIdentity = value => {
  if (
    typeof value !== 'string' ||
    !/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/.test(
      value
    )
  )
    throw new Error('Invalid local calendar identity');
  return value;
};

const speechPath = (accountId, key) => {
  if (
    typeof key !== 'string' ||
    !/^[a-zA-Z0-9][a-zA-Z0-9:_-]{15,99}$/.test(key)
  )
    throw new Error('Invalid institutional speech request');
  return `${base(accountId)}/audio_synthesis/${encodeURIComponent(key)}`;
};

export default {
  institutionalSpeechConfiguration: (accountId, unitId, signal) =>
    axios.get(`${base(accountId)}/audio_synthesis/configuration`, {
      params: { unit_id: recordIdentity(unitId) },
      signal,
      timeout: 20000,
    }),
  generateInstitutionalSpeech: (accountId, unitId, key, parameters) =>
    axios.post(
      `${base(accountId)}/audio_synthesis`,
      {
        unit_id: recordIdentity(unitId),
        institutional_speech_key: key,
        institutional_speech_parameters: parameters,
      },
      { timeout: 90000 }
    ),
  institutionalSpeechRequest: (accountId, unitId, key) =>
    axios.get(speechPath(accountId, key), {
      params: { unit_id: recordIdentity(unitId) },
      timeout: 20000,
    }),
  institutionalSpeechPreview: (accountId, unitId, key, signal) =>
    axios.get(`${speechPath(accountId, key)}/preview`, {
      params: { unit_id: recordIdentity(unitId) },
      responseType: 'blob',
      signal,
      timeout: 30000,
    }),
  cancelInstitutionalSpeech: (accountId, unitId, key) =>
    axios.delete(speechPath(accountId, key), {
      params: { unit_id: recordIdentity(unitId) },
      timeout: 20000,
    }),
  saveInstitutionalSpeech: (accountId, key, body) =>
    axios.post(`${speechPath(accountId, key)}/save`, body, { timeout: 90000 }),
  unitRecordingPolicyDraft: (accountId, unitId, options = {}) =>
    axios.get(
      `${base(accountId)}/unit_recording_policy_drafts/${recordIdentity(unitId)}`,
      { signal: options.signal, timeout: 20000 }
    ),
  updateUnitRecordingPolicyDraft: (accountId, unitId, draft, revision) =>
    axios.patch(
      `${base(accountId)}/unit_recording_policy_drafts/${recordIdentity(unitId)}`,
      { recording_policy_draft: draft, expected_revision: revision },
      { timeout: 20000 }
    ),
  recordingRelationshipActivities: (accountId, id, page = 1, options = {}) =>
    axios.get(
      `${base(accountId)}/recordings/${recordIdentity(id)}/relationship_activities`,
      {
        params: { page },
        signal: options.signal,
        timeout: 20000,
      }
    ),
  createRecordingRelationshipActivity: (accountId, id, input) =>
    axios.post(
      `${base(accountId)}/recordings/${recordIdentity(id)}/relationship_activities`,
      {
        relationship_activity: i…22854 tokens truncated…nt-id="accountId"
      :asset-id="assetId"
      :unit-id="unitId"
      :can-manage="canManage"
      :context-key="contextKey"
      @denied="queueDenied"
    />
    <div
      v-else
      class="min-w-0 space-y-3 text-sm text-n-slate-12"
      data-audio-usages
    >
      <p
        class="break-words rounded-lg border border-n-amber-6 bg-n-amber-2 p-3 text-n-amber-11"
      >
        {{ label('LIMITS') }}
      </p>
      <p v-if="loading" role="status">{{ label('LOADING') }}</p>
      <div v-else-if="error" role="alert" class="space-y-2 text-n-ruby-11">
        <p>{{ label('ERROR') }}</p>
        <button
          type="button"
          class="text-n-blue-11"
          data-audio-usages-retry
          @click="load(page)"
        >
          {{ label('RETRY') }}
        </button>
      </div>
      <p v-else-if="!items.length">{{ label('EMPTY') }}</p>
      <article
        v-for="item in items"
        :key="item.draft_id"
        class="min-w-0 space-y-2 rounded-lg border border-n-weak p-3"
        :data-audio-usage-draft="item.draft_id"
      >
        <h4 class="break-words font-semibold">{{ item.name }}</h4>
        <p>
          {{ draftDescription(item) }}
        </p>
        <p>{{ label(item.status === 'archived' ? 'ARCHIVED' : 'LOCAL') }}</p>
        <ul class="min-w-0 space-y-2">
          <li
            v-for="reference in item.references"
            :key="reference.node_id"
            class="break-words"
          >
            {{ referenceDescription(reference) }}
            <span class="block break-all">{{
              checksumDescription(reference.sha256)
            }}</span>
          </li>
        </ul>
      </article>
      <nav
        v-if="meta.pages > 1 && !error"
        :aria-label="label('PAGINATION')"
        class="flex flex-wrap items-center gap-3"
      >
        <button
          type="button"
          :disabled="loading || page <= 1"
          @click="load(page - 1)"
        >
          {{ label('PREVIOUS') }}
        </button>
        <span>{{ pageDescription() }}</span>
        <button
          type="button"
          :disabled="loading || page >= meta.pages"
          @click="load(page + 1)"
        >
          {{ label('NEXT') }}
        </button>
      </nav>
    </div>
  </Dialog>
</template>
