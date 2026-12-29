<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import BrdTrunks from './BrdTrunks.vue';
const props = defineProps({
  flow: { type: Object, required: true },
  mode: { type: String, required: true },
  target: { type: Object, default: null },
});
const { t } = useI18n();
const text = k => t('JRC_CONTACT_CENTER.EXTENSION_DESK.' + k);
const pub = k => t('JRC_CONTACT_CENTER.PABX_PUBLICATION.' + k);
const ui = props.flow;
watch(
  () => ui.units,
  units => {
    if (units.length === 1 && !ui.unit) {
      ui.unit = units[0].id;
      ui.load();
    }
  }
);
const modal = ref(null);
const deleting = props.mode === 'delete';
const editing = props.mode === 'edit';
const trunksOnly = props.mode === 'trunks';
const historyOnly = props.mode === 'history' || trunksOnly;
const sources = computed(() => ui.options?.choices.extensions || []);
const candidates = computed(() =>
  sources.value.filter(
    x =>
      /^\d{3,4}$/.test(x.name) &&
      (props.target?.remoteId
        ? String(x.external_id) === String(props.target.remoteId) &&
          x.name === props.target.number
        : !!props.target?.extension &&
          String(props.target.extension) === x.technical)
  )
);
const chosen = computed(() =>
  candidates.value.find(x => x.id === ui.draft.source)
);
const validRemoval = computed(
  () => !!chosen.value && ui.draft.extension === chosen.value.name
);
const sourceDetails = computed(() =>
  sources.value.find(x => x.id === ui.draft.source)
);
const trunks = computed(() => ui.options?.choices.trunks || []);
const blocks = { bloqfixo: 'FIXED', bloqcel: 'CELL', bloqinterno: 'INTERNAL' };
function choose(row) {
  ui.draft = {
    source: row?.id ?? '',
    name: row?.label || '',
    extension: row?.name || '',
    area: row?.area || '',
    trunk: trunks.value.find(id => String(id) === String(row?.trunk)) ?? '',
    bloqfixo: row?.bloqfixo ?? '1',
    bloqcel: row?.bloqcel ?? '1',
    bloqinterno: row?.bloqinterno ?? '1',
    bloqintl: '1',
    forwarding: '',
    forward_when: [],
  };
}
watch(
  () => ui.options,
  options => {
    if (!options || historyOnly) return;
    if (deleting) {
      ui.draft = {
        remove: true,
        credential_id: props.target.id,
        credential_revision: props.target.revision,
        extension: '',
        source: candidates.value.length === 1 ? candidates.value[0].id : '',
      };
      return;
    }
    const matches = editing && props.target ? candidates.value : [];
    choose(matches.length === 1 ? matches[0] : null);
  },
  { immediate: true }
);
const unresolved = computed(
  () => editing && props.target && candidates.value.length !== 1
);
const duplicate = computed(
  () =>
    !deleting &&
    !editing &&
    sources.value.some(row => String(row.name) === ui.draft.extension)
);
const title = computed(() => {
  if (deleting) return text('REMOVE');
  if (trunksOnly) return t('JRC_CONTACT_CENTER.BRD_TOOLS.TRUNKS');
  if (historyOnly) return text('HIST_TITLE');
  return text(editing ? 'EDIT_TITLE' : 'TITLE');
});
const locked = computed(() => !!ui.busy || !!ui.review);
const primary =
  'inline-flex min-h-10 items-center justify-center gap-2 rounded-lg bg-gradient-to-r from-blue-600 to-blue-700 px-5 font-semibold text-white shadow-md disabled:opacity-50';
const input =
  '!m-0 !h-9 !w-full !rounded-lg !border !border-slate-300 !bg-white !px-3 !text-sm !font-normal !text-slate-900 disabled:!bg-slate-50 disabled:!text-slate-600 dark:disabled:!bg-slate-800 dark:disabled:!text-slate-300 focus:!border-blue-500 dark:!border-slate-600 dark:!bg-slate-800 dark:!text-white';
const field = 'flex min-w-0 flex-col gap-1 text-xs font-semibold';
function cancel() {
  if (ui.busy !== 'publish') ui.close();
}
onMounted(() => modal.value.showModal());
</script>

<template>
  <dialog
    ref="modal"
    aria-labelledby="extension-dialog-title"
    class="fixed inset-0 m-auto max-h-[92dvh] w-[94vw] max-w-4xl overflow-y-auto rounded-2xl border border-blue-100 bg-white p-0 text-sm text-[#111b49] shadow-2xl backdrop:bg-[#071747]/45 backdrop:backdrop-blur-sm dark:border-slate-700 dark:bg-slate-900 dark:text-slate-100"
    @cancel.prevent="cancel"
  >
    <header
      class="flex items-center gap-3 bg-gradient-to-r from-blue-50 via-blue-50 to-white px-5 py-4 dark:from-slate-800 dark:via-blue-950 dark:to-slate-800"
    >
      <span
        class="flex size-11 shrink-0 items-center justify-center rounded-xl bg-gradient-to-br from-blue-500 to-blue-800 text-white shadow-md"
        ><span class="i-lucide-phone size-6"
      /></span>
      <div>
        <h2
          id="extension-dialog-title"
          class="m-0 text-lg font-bold sm:text-xl"
        >
          {{ title }}
        </h2>
        <p v-if="!historyOnly" class="m-0 text-xs">
          {{ text(deleting ? 'DELETE_HELP' : editing ? 'UPDATE' : 'INTRO') }}
        </p>
      </div>
      <button
        type="button"
        class="ml-auto rounded-lg p-2 hover:bg-white/40"
        :aria-label="pub('CLOSE')"
        :disabled="ui.busy === 'publish'"
        @click="cancel"
      >
        <span class="i-lucide-x size-5" />
      </button>
    </header>
    <div class="space-y-4 p-5">
      <label v-if="ui.units.length" :class="field">
        {{ text('UNIT') }}
        <select
          v-model="ui.unit"
          data-publish-unit
          :disabled="locked || !!target?.remoteId"
          :class="input"
          @change="ui.load()"
        >
          <option disabled value="">{{ text('CHOOSE') }}</option>
          <option v-for="item in ui.units" :key="item.id" :value="item.id">
            {{ item.name }}
          </option>
        </select>
      </label>
      <div
        v-if="ui.receipt"
        role="status"
        class="rounded-lg bg-blue-50 p-4 text-blue-950"
      >
        <strong
          >{{
            ui.receipt.operation === 'delete' &&
            ui.receipt.state === 'confirmed'
              ? text('DELETE_DONE')
              : pub(ui.receipt.state)
          }}
          · #{{ ui.receipt.id }}</strong
        >
        <p
          v-if="
            ui.receipt.operation === 'delete' &&
            ui.receipt.state !== 'confirmed'
          "
        >
          {{
            text(
              ui.receipt.state === 'rejected'
                ? 'DELETE_REJECTED'
                : 'DELETE_WAIT'
            )
          }}
        </p>
        <p v-else>
          {{ pub(ui.receipt.state === 'confirmed' ? 'CHECKED' : 'CHECK_NOTE') }}
        </p>
      </div>
      <p
        v-if="ui.message"
        role="alert"
        class="rounded-lg bg-amber-50 p-3 text-amber-950"
      >
        {{ pub(ui.message) }}
      </p>
      <button
        v-if="(ui.receipt || ui.message) && !ui.options && !ui.busy"
        type="button"
        :class="primary"
        @click="ui.load()"
      >
        {{ pub('RELOAD') }}
      </button>
      <template v-if="ui.options">
        <BrdTrunks
          v-if="trunksOnly"
          :key="ui.unit"
          :trunks="trunks"
          :sources="sources"
        />
        <template v-else-if="historyOnly">
          <p v-if="!ui.options.history.length">{{ text('NO_HISTORY') }}</p>
          <div
            v-for="item in ui.options.history"
            :key="item.id"
            class="flex flex-wrap items-center justify-between gap-2 border-b py-2"
          >
            <span
              >#{{ item.id }} ·
              {{ new Date(item.at).toLocaleString('pt-BR') }} ·
              {{ pub(item.operation) }} · {{ pub(item.state) }}</span
            >
            <button
              v-if="['uncertain', 'sending', 'accepted'].includes(item.state)"
              data-reconcile
              type="button"
              :disabled="locked"
              :class="primary"
              @click="ui.submit('check', item)"
            >
              {{ pub('CHECK') }}
            </button>
          </div>
        </template>
        <form
          v-else-if="deleting"
          id="extension-edit-form"
          class="space-y-4"
          @submit.prevent="!locked && validRemoval && ui.submit('review')"
        >
          <p class="rounded-lg bg-red-50 p-3 text-red-900">
            {{ text('DELETE_NOTE') }}
          </p>
          <strong
            >{{ target.name }} · {{ text('SIP') }}
            {{ target.extension }}</strong
          >
          <p v-if="!candidates.length">{{ text('DELETE_MISSING') }}</p>
          <fieldset v-else :disabled="locked" class="space-y-3 border-0 p-0">
            <label :class="field"
              >{{ pub('SOURCE') }}
              <select
                v-model="ui.draft.source"
                required
                data-removal-source
                @change="ui.draft.extension = ''"
              >
                <option disabled value="">—</option>
                <option
                  v-for="source in candidates"
                  :key="source.id"
                  :value="source.id"
                >
                  {{ source.name }} · {{ source.label }} (#{{
                    source.external_id
                  }})
                </option>
              </select>
            </label>
            <label v-if="chosen" :class="field">
              {{ text('TYPE_NUMBER') }} · {{ chosen.name }}
              <input
                v-model="ui.draft.extension"
                data-removal-number
                required
                inputmode="numeric"
                autocomplete="off"
                maxlength="4"
              />
            </label>
          </fieldset>
        </form>
        <p
          v-else-if="unresolved"
          role="alert"
          class="rounded-lg bg-amber-50 p-4 text-amber-900"
        >
          {{ text('NO_MATCH') }}
        </p>
        <form
          v-else
          id="extension-edit-form"
          @submit.prevent="
            !locked &&
              !duplicate &&
              (!editing || ui.draft.source) &&
              ui.submit('review')
          "
        >
          <div class="grid gap-5 md:grid-cols-[minmax(0,1fr)_205px]">
            <fieldset :disabled="locked" class="min-w-0 space-y-3 border-0 p-0">
              <h3
                class="flex items-center gap-2 border-b border-blue-100 pb-2 text-base font-bold"
              >
                <span class="i-lucide-info size-4 text-blue-600" />{{
                  text('DATA')
                }}
              </h3>
              <template v-if="editing && !target">
                <label :class="field"
                  >{{ pub('SOURCE') }}
                  <select
                    data-source
                    :class="input"
                    required
                    :value="ui.draft.source"
                    @change="
                      choose(
                        sources.find(x => String(x.id) === $event.target.value)
                      )
                    "
                  >
                    <option value="" disabled>{{ text('SELECT') }}</option>
                    <option
                      v-for="row in sources"
                      :key="row.id"
                      :value="row.id"
                    >
                      {{ row.name }} · {{ row.label }}
                    </option>
                  </select></label
                >
                <p v-if="!sources.length" class="text-xs">
                  {{ text('NOT_IMPORTED') }} {{ text('IMPORT') }}
                </p>
              </template>
              <div class="grid gap-3 sm:grid-cols-2">
                <label :class="field"
                  >{{ text('EXT') }} *
                  <input
                    v-model="ui.draft.extension"
                    :readonly="editing"
                    :class="input"
                    required
                    inputmode="numeric"
                    pattern="[0-9]{3,4}"
                    maxlength="4"
                    :placeholder="text('EXAMPLE_NUMBER')"
                  />
                </label>
                <label :class="field"
                  >{{ text('NAME') }} *
                  <input
                    v-model.trim="ui.draft.name"
                    data-name
                    :class="input"
                    required
                    maxlength="80"
                    :placeholder="text('EG')"
                  />
                </label>
              </div>
              <div
                class="grid gap-3"
                :class="editing ? 'sm:grid-cols-3' : 'sm:grid-cols-2'"
              >
                <label :class="field"
                  >{{ text('AREA') }} *
                  <input
                    v-model="ui.draft.area"
                    :class="input"
                    required
                    inputmode="numeric"
                    pattern="[0-9]{2}"
                    maxlength="2"
                    :placeholder="text('EXAMPLE_AREA')"
                  />
                </label>
                <label v-if="editing" :class="field">
                  {{ text('CALLER_ID') }}
                  <input
                    disabled
                    :class="input"
                    :value="sourceDetails?.caller_hint || text('AT_PABX')"
                  />
                </label>
                <label :class="field"
                  >{{ text('TRUNK') }} *
                  <select v-model="ui.draft.trunk" required :class="input">
                    <option disabled value="">{{ text('CHOOSE') }}</option>
                    <option v-for="id in trunks" :key="id" :value="id">
                      #{{ id }}
                    </option>
                  </select>
                </label>
              </div>
              <div v-if="editing" class="grid gap-3 sm:grid-cols-3">
                <label :class="field"
                  >{{ text('RECORDING') }}
                  <input
                    disabled
                    :class="input"
                    :value="
                      sourceDetails?.recording
                        ? text('REC_' + sourceDetails.recording)
                        : text('AT_PABX')
                    "
                  />
                </label>
                <label :class="field">
                  <span>{{ text('SHIFT') }}</span>
                  <input disabled :class="input" :value="text('AT_PABX')" />
                </label>
                <label :class="field"
                  >{{ text('FORWARD') }}
                  <input
                    disabled
                    :class="input"
                    :value="
                      sourceDetails?.forwarding
                        ? text('FWD_' + sourceDetails.forwarding)
                        : text('AT_PABX')
                    "
                  />
                </label>
              </div>
              <details class="rounded-xl border border-blue-200 p-3">
                <summary
                  class="cursor-pointer text-sm font-semibold text-blue-700"
                >
                  {{ text('MORE_SETTINGS') }}
                </summary>
                <p class="my-2 text-xs">{{ text('MORE_NOTE') }}</p>
                <div class="grid gap-3 sm:grid-cols-2">
                  <label :class="field">
                    <span>{{ text('NEW_BINA') }}</span>
                    <input
                      v-model.trim="ui.draft.identify"
                      :class="input"
                      inputmode="tel"
                      pattern="[+]?[0-9]{3,20}"
                      :placeholder="text('LEAVE')"
                    />
                  </label>
                  <label :class="field">
                    <span>{{ text('SHIFT') }}</span>
                    <select v-model="ui.draft.expediente" :class="input">
                      <option value="">{{ text('LEAVE') }}</option>
                      <option
                        v-for="shift in ui.options?.choices.shifts"
                        :key="shift.id"
                        :value="shift.id"
                      >
                        {{ shift.name }}
                      </option>
                    </select>
                  </label>
                  <label
                    v-for="key in ['gravacao', 'pinCode']"
                    :key="key"
                    :class="field"
                  >
                    {{ text(key === 'gravacao' ? 'RECORDING' : 'NEW_PIN') }}
                    <select v-model="ui.draft[key]" :class="input">
                      <option value="">{{ text('LEAVE') }}</option>
                      <option value="Y">{{ text('YES_PIN') }}</option>
                      <option value="N">{{ text('NO_PIN') }}</option>
                    </select>
                  </label>
                </div>
                <div class="mt-3 grid gap-3 sm:grid-cols-2">
                  <label :class="field">
                    {{ text('FORWARD_MODE') }}
                    <select
                      v-model="ui.draft.forwarding"
                      :class="input"
                      @change="ui.draft.forward_target = ''"
                    >
                      <option value="">{{ text('LEAVE') }}</option>
                      <option
                        v-for="forwardMode in ['0', 'R', 'Q', 'E']"
                        :key="forwardMode"
                        :value="forwardMode"
                      >
                        {{ text('FORWARD_' + forwardMode) }}
                      </option>
                    </select>
                  </label>
                  <template
                    v-if="['R', 'Q', 'E'].includes(ui.draft.forwarding)"
                  >
                    <label :class="field">
                      {{ text('FORWARD_TARGET') }}
                      <input
                        v-if="ui.draft.forwarding === 'E'"
                        v-model="ui.draft.forward_target"
                        required
                        inputmode="tel"
                        pattern="[1-9][0-9]{7,14}"
                        :class="input"
                      />
                      <select
                        v-else
                        v-model="ui.draft.forward_target"
                        required
                        :class="input"
                      >
                        <option value="">{{ text('FORWARD_CHOOSE') }}</option>
                        <option
                          v-for="row in ui.draft.forwarding === 'R'
                            ? sources.filter(x => x.id !== ui.draft.source)
                            : ui.options.choices.queues?.filter(
                                x => x.external_id
                              )"
                          :key="row.id"
                          :value="row.id"
                        >
                          {{ row.name }}
                        </option>
                      </select>
                    </label>
                    <fieldset class="flex flex-wrap items-center gap-3">
                      <legend class="mb-2">{{ text('FORWARD_WHEN') }}</legend>
                      <label
                        v-for="reason in ['O', 'D', 'N']"
                        :key="reason"
                        class="flex items-center gap-1"
                      >
                        <input
                          v-model="ui.draft.forward_when"
                          type="checkbox"
                          :value="reason"
                        />
                        {{ text('FORWARD_' + reason) }}
                      </label>
                    </fieldset>
                    <label
                      v-if="ui.draft.forward_when.includes('N')"
                      :class="field"
                    >
                      {{ text('FORWARD_WAIT') }}
                      <input
                        v-model="ui.draft.forward_after"
                        :class="input"
                        type="number"
                        required
                        min="1"
                        max="9999"
                      />
                    </label>
                  </template>
                </div>
              </details>
              <p
                v-if="duplicate || !trunks.length"
                role="alert"
                class="text-amber-700 dark:text-amber-300"
              >
                {{ text(duplicate ? 'DUPLICATE' : 'NO_TRUNK') }}
              </p>
              <h3
                class="flex items-center gap-2 border-t border-blue-100 pt-3 text-base font-bold"
              >
                <span
                  class="i-lucide-sliders-horizontal size-4 text-blue-600"
                />{{ text('RULES') }}
              </h3>
              <p class="text-xs text-slate-600 dark:text-slate-300">
                {{ text('RULE_NOTICE') }}
              </p>
              <div class="flex flex-wrap items-center gap-x-5 gap-y-2">
                <label
                  v-for="(key, fieldName) in blocks"
                  :key="key"
                  class="inline-flex items-center gap-2 text-sm"
                >
                  <input
                    v-model="ui.draft[fieldName]"
                    type="checkbox"
                    true-value="1"
                    false-value="0"
                    class="!m-0 size-4 accent-blue-700"
                  />
                  {{ text(key) }}
                </label>
                <label class="inline-flex items-center gap-2 text-sm">
                  <input
                    type="checkbox"
                    checked
                    disabled
                    class="!m-0 size-4 accent-blue-700"
                  />
                  {{ text('INTERNATIONAL') }}
                </label>
                <span v-if="editing" class="flex items-center gap-1 text-xs">
                  <span class="i-lucide-lock size-3" />{{ text('PIN') }}</span
                >
              </div>
            </fieldset>
            <aside
              class="rounded-xl border border-blue-100 bg-gradient-to-b from-white to-blue-50/70 p-4 dark:border-slate-700 dark:from-slate-800 dark:to-blue-950"
            >
              <div
                class="relative mx-auto mb-3 hidden size-16 items-center justify-center rounded-full bg-blue-50 md:flex"
              >
                <span class="i-lucide-phone-call size-9 text-blue-700" />
                <span
                  class="absolute bottom-0 right-0 flex size-9 items-center justify-center rounded-full border-2 border-white bg-emerald-500 text-white"
                  ><span
                    :class="editing ? 'i-lucide-check' : 'i-lucide-plus'"
                    class="size-5"
                /></span>
              </div>
              <h3 class="mb-3 flex items-center gap-2 font-bold">
                <span class="i-lucide-lightbulb size-4 text-blue-600" />{{
                  text('TIPS')
                }}
              </h3>
              <ul class="m-0 list-none space-y-3 p-0 text-xs leading-5">
                <li
                  v-for="n in editing ? [2, 3, 4] : [1, 2, 3, 4]"
                  :key="n"
                  class="flex items-start gap-2"
                >
                  <span
                    class="i-lucide-circle-check mt-0.5 size-4 shrink-0 text-emerald-600"
                  />{{ text('TIP' + n) }}
                </li>
              </ul>
            </aside>
          </div>
          <section
            v-if="editing"
            class="mt-4 space-y-3 border-t border-blue-100 pt-3"
          >
            <div class="grid gap-4 sm:grid-cols-2">
              <div>
                <h3 class="flex items-center gap-2 font-bold">
                  <span class="i-lucide-monitor size-4 text-blue-700" />{{
                    text('WEB')
                  }}
                </h3>
                <p
                  class="mt-1 text-xs leading-5 text-slate-600 dark:text-slate-300"
                >
                  {{ text('WEB_HINT') }}
                </p>
              </div>
              <div>
                <h3 class="flex items-center gap-2 font-bold">
                  <span class="i-lucide-layers size-4 text-blue-700" />{{
                    text('SIP_SETTINGS')
                  }}
                </h3>
                <p
                  class="mt-1 text-xs leading-5 text-slate-600 dark:text-slate-300"
                >
                  {{ text('SIP_HINT') }}
                </p>
              </div>
            </div>
            <div
              v-if="target && !target.remoteId"
              class="grid grid-cols-2 gap-2 rounded-xl border border-blue-100 bg-blue-50/60 p-3 text-xs sm:grid-cols-3 dark:bg-slate-800"
            >
              <div>
                <span class="block">{{ text('SIP_NUMBER') }}</span
                ><strong>{{ target.extension }}</strong>
              </div>
              <div>
                <span class="block">{{ text('ACCESS') }}</span
                ><strong>{{
                  text(target.enabled ? 'ACTIVE' : 'INACTIVE')
                }}</strong>
              </div>
              <div class="flex items-center gap-2">
                <span class="i-lucide-lock size-4" />{{ text('SIP_PRIVATE') }}
              </div>
            </div>
          </section>
        </form>
      </template>
      <div
        v-if="ui.review"
        data-publish-review
        class="rounded-xl border border-amber-300 bg-amber-50 p-3 text-amber-950"
      >
        <strong>{{
          text(deleting ? 'DELETE_VERIFIED' : 'REVIEW_NOTE')
        }}</strong>
        <label class="mt-2 flex items-start gap-2"
          ><input
            v-model="ui.confirmed"
            data-publish-consent
            type="checkbox"
            :disabled="!!ui.busy"
          />{{ pub('CONSENT') }}</label
        >
      </div>
      <p v-if="ui.busy" role="status">
        {{ pub(ui.busy === 'publish' ? 'SENDING' : 'READING') }}
      </p>
    </div>
    <footer
      class="flex flex-wrap items-center justify-between gap-2 border-t border-blue-100 px-5 py-4"
    >
      <button
        type="button"
        class="flex items-center gap-2 rounded-lg border border-blue-100 px-4 py-2 font-semibold"
        :disabled="ui.busy === 'publish'"
        @click="cancel"
      >
        <span class="i-lucide-x size-4" />{{ text('CANCEL') }}
      </button>
      <template v-if="ui.review">
        <button
          type="button"
          class="ml-auto font-semibold"
          :disabled="locked && !!ui.busy"
          @click="ui.edit()"
        >
          {{ text('BACK') }}
        </button>
        <button
          type="button"
          data-send
          :class="
            deleting
              ? 'rounded-lg bg-red-700 px-4 py-2 font-semibold text-white disabled:opacity-40'
              : primary
          "
          :disabled="!ui.confirmed || !!ui.busy"
          @click="ui.submit('publish')"
        >
          <span class="i-lucide-check size-4" />{{
            text(deleting ? 'DELETE_CONFIRM' : 'SAVE')
          }}
        </button>
      </template>
      <button
        v-else-if="ui.options && !historyOnly && !unresolved"
        data-review-write
        type="submit"
        form="extension-edit-form"
        :class="primary"
        :disabled="
          locked ||
          (deleting
            ? !validRemoval
            : duplicate || !trunks.length || (editing && !ui.draft.source))
        "
      >
        <span class="i-lucide-check size-4" />{{
          text(deleting ? 'DELETE_REVIEW' : 'REVIEW')
        }}
      </button>
    </footer>
  </dialog>
</template>
