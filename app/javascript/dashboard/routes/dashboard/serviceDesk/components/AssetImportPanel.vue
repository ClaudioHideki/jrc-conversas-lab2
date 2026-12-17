<script setup>
import { computed, onBeforeUnmount, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import Button from 'dashboard/components-next/button/Button.vue';
import API from 'dashboard/api/serviceDeskResources';

const props = defineProps({
  accountId: { type: String, required: true },
  unitId: { type: String, required: true },
  categories: { type: Array, required: true },
});
const emit = defineEmits(['imported', 'close']);
const { t } = useI18n();
const label = (key, values) =>
  t(`JRC_SERVICE_DESK.ASSET_CATALOG.${key}`, values);
const native = [
  'name',
  'code',
  'description',
  'asset_tag',
  'serial',
  'manufacturer',
  'model',
  'location',
  'physical_quantity',
  'operational_status',
  'operating_system',
  'hostname',
  'ip_address',
  'mac_address',
  'purchase_date',
  'warranty_until',
];
const types = [
  'text',
  'long_text',
  'integer',
  'decimal',
  'money',
  'date',
  'boolean',
  'email',
  'phone',
  'url',
];
const normalize = value =>
  value
    .normalize('NFD')
    .replace(/\p{Diacritic}/gu, '')
    .toLowerCase()
    .trim();
const suggestions = {
  'aparelhos celular': 'Celulares',
  notebooks: 'Notebooks',
  'estoque notebook': 'Notebooks',
  cpu: 'Computadores e CPUs',
  headset: 'Headsets',
  'carregador de celular': 'Carregadores de celular',
};
const columnAliases = {
  nome: 'name',
  aparelho: 'name',
  modelo: 'name',
  'descricao/modelo': 'name',
  'desricao/modelo': 'name',
  descricao: 'name',
  quantidade: 'physical_quantity',
  patrimonio: 'asset_tag',
  'número de série': 'serial',
  'numero de serie': 'serial',
  'imei/serial': 'serial',
  imei: 'serial',
  sn: 'serial',
  fabricante: 'manufacturer',
};
const customAliases = {
  glpi: 'glpi_reference',
  setor: 'department',
  'data da entrega': 'delivery_date',
  'data da entrega ao colaborador': 'delivery_date',
  valor: 'unit_value',
  valores: 'unit_value',
  'n da nf': 'purchase_invoice',
  fornecedor: 'supplier',
  'termo de responsabilidade': 'custody_reference',
  'usuario ti': 'it_user',
  processador: 'processor',
  memoria: 'memory',
  armazenamento: 'storage',
  'gmail backup': 'backup_email',
};
const file = ref(null);
const isJrcFile = computed(() =>
  /^controle[\s_]+dos[\s_]+equipamentos[\s_]+jrc[\s_]+atualizado(?:\s*\(\d+\))?\.xlsx$/i.test(
    file.value?.name || ''
  )
);
const result = ref(null);
const sheets = ref([]);
const busy = ref(false);
const error = ref(false);
const outcome = ref(null);
const check = ref(null);
const newField = ref(null);
const batches = ref([]);
const reversing = ref(null);
const controller = new AbortController();
onBeforeUnmount(() => controller.abort());
const activeCategories = computed(() =>
  props.categories.filter(row => row.active)
);
const selected = computed(() => sheets.value.filter(sheet => sheet.selected));
const mayConfirm = computed(
  () =>
    selected.value.length > 0 &&
    selected.value.every(
      sheet =>
        sheet.category_id &&
        Object.values(sheet.columns).includes('name') &&
        Object.values(sheet.columns).every(value => value !== null)
    )
);
const fieldsFor = sheet => [
  ...(
    activeCategories.value.find(row => row.id === sheet.category_id)
      ?.field_definitions || []
  ).filter(field => field.active !== false && field.importable),
  ...sheet.new_fields,
];
const suggestedColumns = (sheet, category) => {
  const fields = (category?.field_definitions || []).filter(
    field => field.importable && field.active !== false
  );
  const used = new Set();
  return Object.fromEntries(
    Object.entries(sheet.columns).map(([column, header]) => {
      const normalizedHeader = normalize(header).replace(/\s+/g, ' ');
      const match = fields.find(
        field =>
          field.key === normalizedHeader ||
          field.key === customAliases[normalizedHeader]
      );
      let target = null;
      if (column === sheet.name_column) target = 'name';
      else if (native.includes(normalizedHeader)) target = normalizedHeader;
      else if (match) target = 'custom:' + match.key;
      else target = columnAliases[normalizedHeader] || null;
      if (used.has(target)) target = null;
      if (target) used.add(target);
      return [column, target];
    })
  );
};
const selection = computed(() =>
  selected.value.map(sheet => ({
    sheet: sheet.name,
    category_id: sheet.category_id,
    columns: sheet.columns,
    new_fields: sheet.new_fields,
  }))
);
const signature = computed(() => JSON.stringify(selection.value));
const preview = async () => {
  if (!file.value || busy.value) return;
  busy.value = true;
  error.value = false;
  result.value = null;
  check.value = null;
  outcome.value = null;
  try {
    const data = await API.importAssets(
      props.accountId,
      props.unitId,
      file.value,
      null,
      controller.signal
    );
    if (data.account_id !== props.accountId || data.unit_id !== props.unitId)
      throw new Error('Invalid import unit');
    result.value = data;
    sheets.value = data.sheets.map(sheet => {
      const saved = sheet.saved_mapping;
      const savedCategory = activeCategories.value.find(
        row => row.id === String(saved?.category_id)
      );
      const category =
        savedCategory ||
        activeCategories.value.find(
          row =>
            row.name ===
            (sheet.suggested_category || suggestions[normalize(sheet.name)])
        );
      return {
        ...sheet,
        selected: false,
        category_id: category?.id || '',
        columns: savedCategory
          ? Object.fromEntries(
              Object.entries(saved.columns).map(([column, target]) => [
                column,
                target?.startsWith('custom:') &&
                !savedCategory.field_definitions.some(
                  field =>
                    field.key === target.slice(7) &&
                    field.active !== false &&
                    field.importable
                )
                  ? null
                  : target,
              ])
            )
          : suggestedColumns(sheet, category),
        headers: sheet.columns,
        new_fields: [],
      };
    });
  } catch {
    error.value = true;
  } finally {
    busy.value = false;
  }
};
const importJrc = async (reconcile = false) => {
  if (!file.value || busy.value) return;
  error.value = false;
  busy.value = true;
  try {
    const data = await API.importAssets(
      props.accountId,
      props.unitId,
      file.value,
      { operation: 'jrc', reconcile },
      controller.signal
    );
    if (data.account_id !== props.accountId || data.unit_id !== props.unitId)
      throw new Error('Invalid import unit');
    outcome.value = data;
    emit('imported');
  } catch {
    error.value = true;
  } finally {
    busy.value = false;
  }
};
const runMapping = async operation => {
  if (!mayConfirm.value || busy.value) return;
  if (operation === 'confirm' && check.value?.signature !== signature.value)
    return;
  busy.value = true;
  error.value = false;
  const currentSignature = signature.value;
  try {
    const data = await API.importAssets(
      props.accountId,
      props.unitId,
      file.value,
      {
        digest: result.value.digest,
        sheets: selection.value,
        operation,
      },
      controller.signal
    );
    if (data.account_id !== props.accountId || data.unit_id !== props.unitId)
      throw new Error('Invalid import unit');
    if (operation === 'review') {
      check.value = { ...data, signature: currentSignature };
    } else {
      outcome.value = data;
      emit('imported');
    }
  } catch {
    error.value = true;
  } finally {
    busy.value = false;
  }
};
const startField = (sheet, column, header) => {
  newField.value = {
    sheet,
    column,
    field: {
      key: normalize(header)
        .replace(/[^a-z0-9]+/g, '_')
        .replace(/^[^a-z]+|_+$/g, '')
        .slice(0, 64),
      name: header,
      type: 'text',
      active: true,
      importable: true,
      exportable: true,
    },
  };
};
const stageField = () => {
  const { sheet, column, field } = newField.value;
  if (fieldsFor(sheet).some(item => item.key === field.key)) return;
  sheet.new_fields.push(field);
  sheet.columns[column] = 'custom:' + field.key;
  newField.value = null;
};
const readBatches = async () => {
  error.value = false;
  try {
    const data = await API.importBatches(
      props.accountId,
      props.unitId,
      controller.signal
    );
    if (data.account_id !== props.accountId || data.unit_id !== props.unitId)
      throw new Error('Invalid import batch unit');
    batches.value = data.items;
  } catch {
    error.value = true;
  }
};
const reverse = async () => {
  if (!reversing.value || busy.value) return;
  busy.value = true;
  error.value = false;
  try {
    await API.reverseImport(
      props.accountId,
      props.unitId,
      reversing.value,
      controller.signal
    );
    reversing.value = null;
    await readBatches();
    emit('imported');
  } catch {
    error.value = true;
  } finally {
    busy.value = false;
  }
};
</script>

<template>
  <section class="grid gap-4 rounded-xl border border-n-weak bg-n-solid-1 p-4">
    <div class="flex items-center justify-between gap-2">
      <h3 class="font-semibold">{{ label('import') }}</h3>
      <Button variant="ghost" :label="label('cancel')" @click="emit('close')" />
    </div>
    <form
      class="flex flex-wrap items-center gap-3"
      @submit.prevent="isJrcFile ? importJrc() : preview()"
    >
      <input
        type="file"
        accept=".xlsx,.csv"
        required
        :aria-label="label('import')"
        :disabled="busy"
        @change="
          file = $event.target.files[0];
          result = null;
          outcome = null;
          error = false;
        "
      />
      <Button
        type="submit"
        :is-loading="busy"
        :label="label(isJrcFile ? 'import_jrc' : 'preview')"
      />
      <Button
        v-if="isJrcFile"
        type="button"
        variant="outline"
        :disabled="busy"
        :label="label('reconcile_status')"
        @click="importJrc(true)"
      />
    </form>
    <p v-if="error" role="alert" class="text-sm text-n-ruby-11">
      {{ label('import_error') }}
    </p>
    <template v-if="result && !outcome">
      <p v-if="result.excluded.length" class="text-sm">
        {{ label('excluded') }} {{ result.excluded.join(', ') }}
      </p>
      <details
        v-for="sheet in sheets"
        :key="sheet.name"
        class="rounded-lg border border-n-weak p-3"
      >
        <summary>
          {{ sheet.name }} · {{ label('sheet_rows', { count: sheet.rows }) }}
        </summary>
        <label class="my-2 flex items-center gap-2"
          ><input v-model="sheet.selected" type="checkbox" />{{
            label('select_sheet')
          }}</label
        >
        <template v-if="sheet.selected">
          <label class="grid max-w-sm gap-1"
            >{{ label('category') }}
            <select
              v-model="sheet.category_id"
              @change="
                sheet.new_fields = [];
                Object.keys(sheet.columns)
                  .filter(key => sheet.columns[key]?.startsWith('custom:'))
                  .forEach(key => (sheet.columns[key] = null));
              "
            >
              <option value="">{{ label('none') }}</option>
              <option
                v-for="row in activeCategories"
                :key="row.id"
                :value="row.id"
              >
                {{ row.name }}
              </option>
            </select>
          </label>
          <div
            v-for="(header, column) in sheet.headers"
            :key="column"
            class="my-2 flex flex-wrap items-end gap-2"
          >
            <label class="grid min-w-52 gap-1 text-sm"
              >{{ column }} · {{ header }}
              <select v-model="sheet.columns[column]">
                <option :value="null">{{ label('unmapped') }}</option>
                <option value="">{{ label('ignore') }}</option>
                <option v-for="key in native" :key="key" :value="key">
                  {{ key }}
                </option>
                <option
                  v-for="field in fieldsFor(sheet)"
                  :key="field.key"
                  :value="'custom:' + field.key"
                >
                  {{ field.name }}
                </option>
              </select>
            </label>
            <Button
              v-if="sheet.category_id"
              variant="ghost"
              :label="label('create_from_column')"
              @click="startField(sheet, column, header)"
            />
          </div>
        </template>
      </details>
      <form
        v-if="newField"
        class="flex flex-wrap items-end gap-2 rounded-lg border border-n-weak p-3"
        @submit.prevent="stageField"
      >
        <label class="grid gap-1"
          >{{ label('name')
          }}<input
            v-model.trim="newField.field.name"
            required
            maxlength="100"
            type="text"
        /></label>
        <label class="grid gap-1"
          >{{ label('key')
          }}<input
            v-model="newField.field.key"
            pattern="[a-z][a-z0-9_]{0,63}"
            required
        /></label>
        <label class="grid gap-1"
          >{{ label('type')
          }}<select v-model="newField.field.type">
            <option v-for="type in types" :key="type" :value="type">
              {{ label(type) }}
            </option>
          </select></label
        >
        <Button type="submit" :label="label('add_field')" />
        <Button
          variant="ghost"
          :label="label('cancel')"
          @click="newField = null"
        />
      </form>
      <Button
        :disabled="!mayConfirm || busy || !!newField"
        :is-loading="busy"
        :label="label('review_mapping')"
        @click="runMapping('review')"
      />
      <div
        v-if="check?.signature === signature"
        role="status"
        class="grid gap-2"
      >
        <p>
          {{ label('ready_rows', { count: check.ready, units: check.units }) }}
        </p>
        <p
          v-for="record in check.skipped"
          :key="`${record.sheet}:${record.row}`"
          class="text-sm"
        >
          {{ record.sheet }} · {{ record.row }} · {{ label(record.reason) }}
        </p>
        <Button
          :disabled="busy || !check.ready"
          :label="label('confirm_import')"
          @click="runMapping('confirm')"
        />
      </div>
    </template>
    <div v-if="outcome" role="status">
      <p v-if="outcome.updated !== undefined">
        {{ label('statuses_updated', { count: outcome.updated }) }}
      </p>
      <p v-else>{{ label('imported', { count: outcome.imported }) }}</p>
      <p
        v-for="record in outcome.skipped"
        :key="`${record.sheet}:${record.row}`"
        class="text-sm"
      >
        {{ record.sheet }} · {{ record.row }} · {{ label(record.reason) }}
      </p>
    </div>
    <details
      class="rounded-lg border border-n-weak p-3"
      @toggle="$event.target.open && readBatches()"
    >
      <summary>{{ label('import_history') }}</summary>
      <div
        v-for="batch in batches"
        :key="batch.id"
        class="mt-3 flex flex-wrap items-center gap-2"
      >
        <span class="break-all"
          >{{ batch.filename }} ·
          {{ label('imported', { count: batch.imported }) }}</span
        >
        <span v-if="batch.reversed_at">{{ label('reversed') }}</span>
        <Button
          v-else-if="batch.imported"
          size="sm"
          variant="outline"
          :label="label('reverse')"
          @click="reversing = batch.id"
        />
        <template v-if="reversing === batch.id">
          <p class="text-sm">{{ label('reverse_confirmation') }}</p>
          <Button
            size="sm"
            variant="ghost"
            :label="label('cancel')"
            @click="reversing = null"
          />
          <Button
            size="sm"
            :is-loading="busy"
            :label="label('confirm_reverse')"
            @click="reverse"
          />
        </template>
      </div>
    </details>
  </section>
</template>
