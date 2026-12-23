<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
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
const historyOnly = props.mode === 'history';
const sources = computed(() => ui.options?.choices.extensions || []);
const candidates = computed(() =>
  sources.value.filter(
    x =>
      /^\d{3,4}$/.test(x.name) &&
      String(props.target?.extension) === x.technical
  )
);
const chosen = computed(() =>
  candidates.value.find(x => x.id === ui.draft.source)
);
const validRemoval = computed(
  () => !!chosen.value && ui.draft.extension === chosen.value.name
);
const trunks = computed(() => ui.options?.choices.trunks || []);
const blocks = { bloqfixo: 'FIXED', bloqcel: 'CELL', bloqinterno: 'INTERNAL' };
function choose(row) {
  ui.draft = {
    source: row?.id ?? '',
    name: row?.label || '',
    extension: row?.name || '',
    area: '',
    trunk: '',
    bloqfixo: '1',
    bloqcel: '1',
    bloqinterno: '1',
    bloqintl: '1',
  };
}
watch(
  () => ui.options,
  options => {
    if (!options) return;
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
    const matches =
      editing && props.target
        ? sources.value.filter(
            x => String(x.name) === String(props.target.extension)
          )
        : [];
    choose(matches.length === 1 ? matches[0] : null);
  }
);
const duplicate = computed(
  () =>
    !deleting &&
    !editing &&
    sources.value.some(row => String(row.name) === ui.draft.extension)
);
const title = computed(() => {
  if (deleting) return text('REMOVE');
  if (historyOnly) return text('HIST_TITLE');
  return text(editing ? 'EDIT_TITLE' : 'TITLE');
});
const locked = computed(() => !!ui.busy || !!ui.review);
const primary =
  'inline-flex min-h-10 items-center justify-center gap-2 rounded-lg bg-gradient-to-r from-indigo-600 to-violet-700 px-5 font-semibold text-white shadow-md disabled:opacity-50';
const input =
  '!m-0 !h-10 !w-full !rounded-lg !border !border-indigo-100 !bg-white !px-3 !text-sm !font-normal !text-slate-900 focus:!border-violet-500 dark:!border-slate-600 dark:!bg-slate-800 dark:!text-white';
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
    class="fixed inset-0 m-auto max-h-[92dvh] w-[94vw] max-w-4xl overflow-y-auto rounded-2xl border border-indigo-100 bg-white p-0 text-sm text-[#111b49] shadow-2xl backdrop:bg-[#071747]/45 backdrop:backdrop-blur-sm dark:border-slate-700 dark:bg-slate-900 dark:text-slate-100"
    @cancel.prevent="cancel"
  >
    <header
      class="flex items-center gap-3 bg-gradient-to-r from-indigo-50 via-violet-100 to-blue-50 px-5 py-4 dark:from-slate-800 dark:via-indigo-950 dark:to-slate-800"
    >
      <span
        class="flex size-11 shrink-0 items-center justify-center rounded-xl bg-gradient-to-br from-indigo-500 to-violet-800 text-white shadow-md"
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
          :disabled="locked"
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
        class="rounded-lg bg-indigo-50 p-4 text-indigo-950"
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
        <template v-if="historyOnly">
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
        <form
          v-else
          id="extension-edit-form"
          @submit.prevent="!locked && !duplicate && ui.submit('review')"
        >
          <div class="grid gap-5 md:grid-cols-[minmax(0,1fr)_216px]">
            <fieldset :disabled="locked" class="min-w-0 space-y-3 border-0 p-0">
              <h3 class="flex items-center gap-2 text-base font-bold">
                <span class="i-lucide-info size-4 text-indigo-600" />{{
                  text('DATA')
                }}
              </h3>
              <template v-if="editing">
                <p v-if="target" class="text-xs">
                  {{ text('TARGET') }} · {{ target.extension }} ·
                  {{ target.name }}<br />{{ text('CONFIRM_SOURCE') }}
                </p>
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
              <p
                v-if="duplicate || !trunks.length"
                role="alert"
                class="text-amber-700 dark:text-amber-300"
              >
                {{ text(duplicate ? 'DUPLICATE' : 'NO_TRUNK') }}
              </p>
              <h3
                class="flex items-center gap-2 border-t border-indigo-100 pt-3 text-base font-bold"
              >
                <span
                  class="i-lucide-sliders-horizontal size-4 text-indigo-600"
                />{{ text('RULES') }}
              </h3>
              <p
                v-if="editing"
                class="text-xs text-amber-700 dark:text-amber-300"
              >
                {{ text('RULE_NOTICE') }}
              </p>
              <div class="grid gap-3 sm:grid-cols-2">
                <label
                  v-for="(key, fieldName) in blocks"
                  :key="key"
                  :class="field"
                  >{{ text(key)
                  }}<select v-model="ui.draft[fieldName]" :class="input">
                    <option value="1">{{ pub('BLOCK') }}</option>
                    <option value="0">{{ pub('ALLOW') }}</option>
                  </select></label
                >
              </div>
            </fieldset>
            <aside
              class="rounded-xl border border-violet-100 bg-gradient-to-b from-white to-indigo-50/70 p-4 dark:border-slate-700 dark:from-slate-800 dark:to-indigo-950"
            >
              <div
                class="relative mx-auto mb-4 hidden size-24 items-center justify-center rounded-full bg-indigo-50 md:flex"
              >
                <span class="i-lucide-phone-call size-14 text-indigo-700" />
                <span
                  class="absolute bottom-0 right-0 flex size-9 items-center justify-center rounded-full border-2 border-white bg-emerald-500 text-white"
                  ><span
                    :class="editing ? 'i-lucide-pencil' : 'i-lucide-plus'"
                    class="size-5"
                /></span>
              </div>
              <h3 class="mb-3 flex items-center gap-2 font-bold">
                <span class="i-lucide-lightbulb size-4 text-indigo-600" />{{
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
      class="flex flex-wrap items-center justify-between gap-2 border-t border-indigo-100 px-5 py-4"
    >
      <button
        type="button"
        class="flex items-center gap-2 rounded-lg border border-indigo-100 px-4 py-2 font-semibold"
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
        v-else-if="ui.options && !historyOnly"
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
