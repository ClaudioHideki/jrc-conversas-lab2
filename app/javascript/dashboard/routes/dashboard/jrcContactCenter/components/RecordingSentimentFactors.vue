<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';

const props = defineProps({ value: { type: Object, default: null } });
const { t } = useI18n();
const impacts = computed(() => ({
  positivo: t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.FACTOR_POSITIVE'),
  negativo: t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.FACTOR_NEGATIVE'),
  neutro: t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.FACTOR_NEUTRAL'),
  nao_determinado: t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.FACTOR_UNKNOWN'),
}));
const state = computed(() => {
  const source = props.value;
  if (!source) return 'not_reported';
  if (source.schema_version !== 1) return 'unavailable';
  if (source.state === 'not_reported' && source.items === null)
    return 'not_reported';
  if (
    source.state !== 'reported' ||
    !Array.isArray(source.items) ||
    source.items.length > 10
  )
    return 'unavailable';
  const valid = source.items.every(
    row =>
      row &&
      typeof row.id === 'string' &&
      /^[0-9a-f]{64}$/.test(row.id) &&
      typeof row.text === 'string' &&
      row.text.trim() &&
      row.text.length <= 600 &&
      Object.hasOwn(impacts.value, row.impact)
  );
  if (
    !valid ||
    new Set(source.items.map(row => row.id)).size !== source.items.length
  )
    return 'unavailable';
  return source.items.length ? 'reported' : 'empty';
});
const message = computed(
  () =>
    ({
      not_reported: t(
        'JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.NICO_FACTORS_NOT_REPORTED'
      ),
      unavailable: t(
        'JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.NICO_FACTORS_UNAVAILABLE'
      ),
      empty: t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.NICO_FACTORS_EMPTY'),
    })[state.value]
);
</script>

<template>
  <section
    class="min-w-0 space-y-2 rounded-lg border border-n-weak p-3"
    data-recording-sentiment-factors
    :data-factor-state="state"
  >
    <h3 class="font-semibold text-n-violet-11">
      {{ t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.NICO_FACTORS') }}
    </h3>
    <p class="text-xs text-n-slate-11">
      {{ t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.NICO_FACTORS_ORIGIN') }}
    </p>
    <ul
      v-if="state === 'reported'"
      class="space-y-2"
      data-context-native-factors
    >
      <li
        v-for="row in value.items"
        :key="row.id"
        class="min-w-0 rounded-lg bg-n-solid-2 p-2"
      >
        <p class="whitespace-pre-wrap break-words" data-native-factor-text>
          {{ row.text }}
        </p>
        <p class="text-xs text-n-slate-11" data-native-factor-impact>
          {{ impacts[row.impact] }}
        </p>
      </li>
    </ul>
    <p
      v-else
      class="text-sm text-n-slate-11"
      :data-context-factors-not-reported="state === 'not_reported' ? '' : null"
      data-native-factors-message
    >
      {{ message }}
    </p>
  </section>
</template>
