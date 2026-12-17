<script setup>
import { computed, nextTick, onBeforeUnmount, reactive, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import API from 'dashboard/api/serviceDeskResources';
import Button from 'dashboard/components-next/button/Button.vue';
import AssetCategoryEditor from './AssetCategoryEditor.vue';
import AssetFieldInput from './AssetFieldInput.vue';
import AssetFilesPanel from './AssetFilesPanel.vue';
import AssetImportPanel from './AssetImportPanel.vue';
import Pagination from 'dashboard/components-next/pagination/PaginationFooter.vue';
import CompanyPicker from 'dashboard/routes/dashboard/jrcCustomers/components/CompanyPicker.vue';
import { useCustomerMaster } from 'dashboard/routes/dashboard/jrcCustomers/useCustomerMaster';
import Lookup from './LookupSelect.vue';
import State from './ServiceDeskState.vue';
import ServiceDeskDialog from './ServiceDeskDialog.vue';
import { useServiceDesk } from '../composables/useServiceDesk';
import {
  decodeResource,
  decodeResources,
  resourceStates,
  resourceTransitions,
} from '../helpers/resourceContract';
import { newRequestKey } from '../helpers/drafts';
import { errorStatus } from '../helpers/session';
import { v2Labels } from '../helpers/v2Labels';
import { serviceDeskRouteName } from '../routeDefinitions';

const props = defineProps({
  unitId: { type: String, required: true },
  kind: { type: String, required: true },
});
const { t } = useI18n();
const labels = computed(() => v2Labels(t));
const session = useServiceDesk();
const { canAccess: masterAvailable } = useCustomerMaster();
const mayChooseCompany = computed(
  () =>
    masterAvailable.value &&
    session.state.status === 'ready' &&
    session.state.context?.effective_permissions?.includes(
      'jrc_service_desk_customers_view'
    )
);
const status = ref('idle');
const result = ref(null);
const appliedFilters = ref(null);
const query = ref('');
const stateFilter = ref('');
const page = ref(1);
const editing = ref(null);
const formOpen = ref(false);
const assetFormTab = ref('general');
const assetFormTabs = ['general', 'technical'];
const busy = ref(false);
const feedback = ref('');
const selectedAsset = ref(null);
const inventorySummary = ref(null);
const facetSummary = ref(null);
const inventorySlice = ref('');
const categories = ref([]);
const canManageCategories = ref(false);
const categoryFilter = ref('');
const invalidDates = ref(false);
const operationalFilter = ref('');
const customFilters = ref({});
const emptyInventoryFilters = {
  name: '',
  code: '',
  asset_tag: '',
  serial: '',
  priority: '',
  manufacturer: '',
  model: '',
  location: '',
  purchase_from: '',
  purchase_to: '',
  owner_account_user_id: '',
  company_id: '',
};
const stockFilters = reactive({ ...emptyInventoryFilters });
const categoryEditor = ref(null);
const importOpen = ref(false);
const stockMovement = ref(null);
const catalogLabel = (key, values) =>
  t(`JRC_SERVICE_DESK.ASSET_CATALOG.${key}`, values);
const categoryIcons = {
  box: 'i-lucide-box',
  smartphone: 'i-lucide-smartphone',
  laptop: 'i-lucide-laptop',
  server: 'i-lucide-server',
  monitor: 'i-lucide-monitor',
  tablet: 'i-lucide-tablet',
  headphones: 'i-lucide-headphones',
  keyboard: 'i-lucide-keyboard',
  mouse: 'i-lucide-mouse',
  webcam: 'i-lucide-webcam',
  plug: 'i-lucide-plug',
  printer: 'i-lucide-printer',
  router: 'i-lucide-router',
  camera: 'i-lucide-camera',
};
const categoryColors = {
  blue: 'text-n-blue-11',
  green: 'text-n-teal-11',
  amber: 'text-n-amber-11',
  violet: 'text-n-iris-11',
  slate: 'text-n-slate-11',
};
const assetStatuses = [
  'in_use',
  'available',
  'stock',
  'reserved',
  'maintenance',
  'defective',
  'missing',
  'stolen',
  'inactive',
  'unusable',
  'disposed',
];
const currentCategory = computed(() =>
  categories.value.find(row => row.id === categoryFilter.value)
);
const customInputs = category =>
  (category?.field_definitions || []).filter(
    field => field.active !== false && field.type !== 'attachment'
  );
const assetFileFields = row =>
  (
    categories.value.find(category => category.id === row.asset_category_id)
      ?.field_definitions || []
  ).filter(field => field.active !== false && field.type === 'attachment');
const editableAssetFields = category =>
  customInputs(category).filter(field => field.key !== 'glpi_reference');
const filterFields = computed(() =>
  customInputs(currentCategory.value).filter(field => field.filterable)
);
const columnPrefs = ref(null);
const columnKey = computed(() => {
  const activeContext = session.state.context;
  return activeContext?.user_id && categoryFilter.value
    ? `jrc-assets-columns:${activeContext.account_id}:${activeContext.user_id}:${props.unitId}:${categoryFilter.value}`
    : '';
});
watch(
  columnKey,
  key => {
    try {
      const stored = key ? JSON.parse(localStorage.getItem(key)) : null;
      columnPrefs.value = Array.isArray(stored) ? stored : null;
    } catch {
      columnPrefs.value = null;
    }
  },
  { immediate: true }
);
const listedFields = computed(() =>
  customInputs(currentCategory.value).filter(field =>
    columnPrefs.value ? columnPrefs.value.includes(field.key) : field.listed
  )
);
const toggleColumn = (field, visible) => {
  const values = new Set(listedFields.value.map(item => item.key));
  if (visible) values.add(field.key);
  else values.delete(field.key);
  columnPrefs.value = [...values];
  if (columnKey.value)
    localStorage.setItem(columnKey.value, JSON.stringify(columnPrefs.value));
};
const inventoryFilters = () => ({
  ...(inventorySlice.value ? { inventory_slice: inventorySlice.value } : {}),
  ...Object.fromEntries(
    Object.entries(stockFilters).filter(([, value]) => value)
  ),
  ...(categoryFilter.value ? { asset_category_id: categoryFilter.value } : {}),
  ...(operationalFilter.value
    ? { operational_status: operationalFilter.value }
    : {}),
  ...(Object.keys(customFilters.value).length
    ? { custom_filters: customFilters.value }
    : {}),
});
const assetSections = [
  {
    title: 'identification',
    fields: [
      'asset_type',
      'asset_tag',
      'serial',
      'manufacturer',
      'model',
      'location',
    ],
  },
  {
    title: 'technical',
    fields: ['operating_system', 'hostname', 'ip_address', 'mac_address'],
  },
  { title: 'purchase', fields: ['purchase_date', 'warranty_until'] },
];
const assetFields = assetSections.flatMap(section => section.fields);
const assetTableFields = ['asset_tag', 'serial', 'manufacturer', 'location'];
const tableFilterFields = ['name', 'code', ...assetTableFields];
const changeFields = ['change_type', 'risk', 'rollback_plan', 'resolution'];
const assetDates = ['purchase_date', 'warranty_until'];
const inventoryFields = details =>
  Object.fromEntries(assetFields.map(field => [field, details?.[field] ?? '']));
const fields = reactive({
  asset_category_id: '',
  operational_status: '',
  physical_quantity: 1,
  custom_values: {},
  name: '',
  code: '',
  description: '',
  state: '',
  priority: 'normal',
  owner_account_user_id: '',
  company_id: '',
  approval_id: '',
  planned_start_at: '',
  planned_end_at: '',
  ticket_ids: '',
  inventory: inventoryFields(),
  change_type: '',
  risk: '',
  rollback_plan: '',
  resolution: '',
});
const formCategory = computed(() =>
  categories.value.find(row => row.id === fields.asset_category_id)
);
const statusTargets = computed(() => {
  const row = editing.value;
  const category = categories.value.find(
    item => item.id === row?.asset_category_id
  );
  return row?.operational_status
    ? category?.status_transitions?.[row.operational_status]
    : undefined;
});
const formStatuses = computed(() =>
  statusTargets.value
    ? [
        editing.value.operational_status,
        ...statusTargets.value.filter(
          target => target !== editing.value.operational_status
        ),
      ]
    : assetStatuses
);
let epoch = 0;
let controller;
const keys = new Map();
const allowed = computed(
  () =>
    session.state.status === 'ready' &&
    session.state.context?.capabilities?.[
      props.kind === 'asset' ? 'assets' : 'changes'
    ]?.index === true &&
    session.state.context.units.some(unit => unit.id === props.unitId)
);
const read = async () => {
  epoch += 1;
  const turn = epoch;
  controller?.abort();
  controller = new AbortController();
  result.value = null;
  selectedAsset.value = null;
  if (!allowed.value) {
    inventorySummary.value = null;
    facetSummary.value = null;
    status.value = props.unitId ? 'denied' : 'idle';
    return;
  }
  const context = session.state.context;
  const selectedInventory = inventoryFilters();
  const selectedFilters = { query: query.value, state: stateFilter.value };
  status.value = 'loading';
  try {
    const payload = await API.list(
      context.account_id,
      {
        unit_id: props.unitId,
        resource_kind: props.kind,
        page: page.value,
        per_page: 20,
        ...(query.value ? { query: query.value } : {}),
        ...(stateFilter.value ? { state: stateFilter.value } : {}),
        ...(props.kind === 'asset'
          ? { ...selectedInventory, inventory_facets: 'true' }
          : {}),
      },
      controller.signal
    );
    if (turn !== epoch || context !== session.state.context) return;
    result.value = decodeResources(
      payload,
      context,
      props.unitId,
      props.kind,
      page.value
    );
    inventorySummary.value = payload.inventory_summary || null;
    facetSummary.value =
      payload.inventory_facets_summary || result.value.summary;
    appliedFilters.value = {
      ...selectedFilters,
      inventory: JSON.stringify(selectedInventory),
    };
    status.value = result.value.items.length ? 'ready' : 'empty';
  } catch (error) {
    if (turn === epoch) status.value = errorStatus(error);
  }
};
const readCategories = async () => {
  if (!allowed.value || props.kind !== 'asset') return;
  const { account_id: account } = session.state.context;
  const unit = props.unitId;
  try {
    const data = await API.categories(account, unit);
    if (
      props.unitId !== unit ||
      session.state.context?.account_id !== account ||
      !allowed.value
    )
      return;
    if (
      data.account_id !== account ||
      data.unit_id !== unit ||
      !Array.isArray(data.items)
    )
      throw new Error('Invalid categories');
    categories.value = data.items;
    canManageCategories.value = data.can_manage === true;
  } catch {
    if (props.unitId === unit && session.state.context?.account_id === account)
      feedback.value = 'error';
  }
};
const filteredFieldLabels = computed(() => {
  const filters = appliedFilters.value;
  if (!filters) return [];
  const inventory = JSON.parse(filters.inventory);
  return [
    filters.query && filters.query,
    filters.state && t(`JRC_SERVICE_DESK.R3.states.${filters.state}`),
    inventory.operational_status && catalogLabel(inventory.operational_status),
    inventory.inventory_slice && catalogLabel(inventory.inventory_slice),
    inventory.asset_category_id && currentCategory.value?.name,
    ...['purchase_from', 'purchase_to'].map(
      key => inventory[key] && `${catalogLabel(key)} ${inventory[key]}`
    ),
    inventory.owner_account_user_id && catalogLabel('owner'),
    inventory.company_id && t('JRC_SERVICE_DESK.FIELDS.company_id'),
    ...tableFilterFields
      .filter(key => inventory[key])
      .map(key => inventory[key]),
    inventory.model && inventory.model,
    inventory.priority &&
      t(`JRC_SERVICE_DESK.R3.priority.${inventory.priority}`),
    ...Object.values(inventory.custom_filters || {}),
  ].filter(Boolean);
});
const applyFilters = () => {
  if (page.value === 1) read();
  else page.value = 1;
};
const submitSearch = event => {
  const dates = Array.from(
    event.currentTarget.querySelectorAll('input[type=date]')
  );
  invalidDates.value =
    dates.some(input => input.validity.badInput) ||
    Boolean(
      stockFilters.purchase_from &&
        stockFilters.purchase_to &&
        stockFilters.purchase_from > stockFilters.purchase_to
    );
  if (!invalidDates.value) applyFilters();
};
const clearFilters = () => {
  query.value = '';
  stateFilter.value = '';
  operationalFilter.value = '';
  inventorySlice.value = '';
  categoryFilter.value = '';
  customFilters.value = {};
  invalidDates.value = false;
  Object.assign(stockFilters, emptyInventoryFilters);
  applyFilters();
};
const chooseCategory = id => {
  categoryFilter.value = id;
  customFilters.value = {};
  applyFilters();
};
const openCategory = (row = null, startField = false) => {
  categoryEditor.value = { row, startField };
};
const saveCategory = async draft => {
  const editor = categoryEditor.value;
  const context = session.state.context;
  const unit = props.unitId;
  if (busy.value || !allowed.value || !canManageCategories.value) return;
  busy.value = true;
  try {
    await API.saveCategory(context.account_id, unit, editor.row, draft);
    if (
      categoryEditor.value !== editor ||
      context !== session.state.context ||
      unit !== props.unitId
    )
      return;
    categoryEditor.value = null;
    await readCategories();
  } catch {
    if (context === session.state.context && unit === props.unitId)
      feedback.value = 'error';
  } finally {
    busy.value = false;
  }
};
watch(
  [
    () => props.unitId,
    () => props.kind,
    () => session.state.context,
    () => session.state.status,
  ],
  () => {
    formOpen.value = false;
    editing.value = null;
    categories.value = [];
    canManageCategories.value = false;
    categoryFilter.value = '';
    operationalFilter.value = '';
    stateFilter.value = '';
    inventorySlice.value = '';
    invalidDates.value = false;
    appliedFilters.value = null;
    facetSummary.value = null;
    inventorySummary.value = null;
    Object.assign(stockFilters, emptyInventoryFilters);
    customFilters.value = {};
    categoryEditor.value = null;
    importOpen.value = false;
    stockMovement.value = null;
    page.value = 1;
    keys.clear();
    read();
    readCategories();
  },
  { immediate: true }
);
watch(page, read);
const localDateTime = value => {
  if (!value) return '';
  const date = new Date(value);
  const local = new Date(date.getTime() - date.getTimezoneOffset() * 60000);
  return local.toISOString().slice(0, 16);
};
const closeAsset = () => {
  selectedAsset.value = null;
  stockMovement.value = null;
};
const begin = row => {
  if (props.kind === 'asset') closeAsset();
  editing.value = row || null;
  assetFormTab.value = 'general';
  formOpen.value = true;
  feedback.value = '';
  Object.assign(fields, {
    asset_category_id: row ? row.asset_category_id : categoryFilter.value,
    operational_status: row?.operational_status || '',
    physical_quantity: row?.physical_quantity ?? 1,
    custom_values: { ...row?.custom_values },
    name: row?.name || '',
    code: row?.code || '',
    description: row?.description || '',
    state: row?.state || (props.kind === 'asset' ? 'active' : 'requested'),
    priority: row?.priority || 'normal',
    owner_account_user_id: row?.owner_account_user_id || '',
    company_id: row?.company_id || '',
    approval_id: row?.approval_id || '',
    planned_start_at: localDateTime(row?.planned_start_at),
    planned_end_at: localDateTime(row?.planned_end_at),
    ticket_ids: row?.ticket_ids.join(', ') || '',
    inventory: inventoryFields(row?.details),
    change_type: row?.details.change_type || '',
    risk: row?.details.risk || '',
    rollback_plan: row?.details.rollback_plan || '',
    resolution: row?.details.resolution || '',
  });
};
const save = async () => {
  if (!allowed.value || busy.value) return;
  const context = session.state.context;
  const unit = props.unitId;
  const kind = props.kind;
  const turn = epoch;
  busy.value = true;
  feedback.value = '';
  try {
    const resource = {
      name: fields.name,
      description: fields.description,
      state: fields.state,
      priority: fields.priority,
      owner_account_user_id: fields.owner_account_user_id || null,
      ...(mayChooseCompany.value
        ? { company_id: fields.company_id || null }
        : {}),
      ticket_ids: fields.ticket_ids
        .split(',')
        .map(value => value.trim())
        .filter(Boolean),
      details:
        props.kind === 'asset'
          ? { ...fields.inventory }
          : {
              change_type: fields.change_type,
              risk: fields.risk,
              rollback_plan: fields.rollback_plan,
              resolution: fields.resolution,
            },
      ...(props.kind === 'change'
        ? {
            approval_id: fields.approval_id || null,
            planned_start_at: fields.planned_start_at
              ? new Date(fields.planned_start_at).toISOString()
              : null,
            planned_end_at: fields.planned_end_at
              ? new Date(fields.planned_end_at).toISOString()
              : null,
          }
        : {}),
      ...(props.kind === 'asset'
        ? {
            asset_category_id: fields.asset_category_id || null,
            operational_status: fields.operational_status || null,
            physical_quantity:
              formCategory.value?.tracking === 'individual'
                ? 1
                : fields.physical_quantity,
            custom_values: Object.fromEntries(
              editableAssetFields(formCategory.value)
                .filter(field => Object.hasOwn(fields.custom_values, field.key))
                .map(field => [field.key, fields.custom_values[field.key]])
            ),
          }
        : {}),
      ...(!editing.value
        ? { code: fields.code || null, resource_kind: props.kind }
        : {}),
    };
    const signature = JSON.stringify(resource);
    if (!keys.has(signature)) keys.set(signature, newRequestKey());
    const acknowledgement = editing.value
      ? await API.update(
          context.account_id,
          unit,
          editing.value,
          resource,
          controller.signal
        )
      : await API.create(
          context.account_id,
          unit,
          resource,
          keys.get(signature),
          controller.signal
        );
    if (
      turn !== epoch ||
      context !== session.state.context ||
      unit !== props.unitId ||
      kind !== props.kind ||
      !allowed.value
    )
      return;
    if (
      acknowledgement.applied !== true ||
      acknowledgement.account_id !== context.account_id
    )
      throw new Error('Invalid resource acknowledgement');
    const persisted = await API.read(
      context.account_id,
      acknowledgement.resource.id,
      controller.signal
    );
    const row = decodeResource(persisted.resource, context, unit, kind);
    if (
      row.name !== resource.name ||
      row.state !== resource.state ||
      (Object.hasOwn(resource, 'company_id') &&
        row.company_id !== resource.company_id) ||
      !resource.ticket_ids.every(id => row.ticket_ids.includes(id))
    )
      throw new Error('Resource readback mismatch');
    if (
      turn !== epoch ||
      context !== session.state.context ||
      unit !== props.unitId ||
      kind !== props.kind ||
      !allowed.value
    )
      return;
    keys.delete(signature);
    formOpen.value = false;
    editing.value = null;
    feedback.value = 'saved';
    await read();
  } catch (error) {
    if (turn === epoch) feedback.value = errorStatus(error);
  } finally {
    busy.value = false;
  }
};
const submitResourceForm = async event => {
  if (props.kind === 'asset') {
    const input = event.currentTarget.querySelector(':invalid');
    if (input) {
      assetFormTab.value = input.closest(
        '[data-asset-section]'
      ).dataset.assetSection;
      await nextTick();
      input.reportValidity();
      return;
    }
  }
  await save();
};
const archive = async row => {
  if (!allowed.value || busy.value) return;
  const context = session.state.context;
  const unit = props.unitId;
  const kind = props.kind;
  const turn = epoch;
  busy.value = true;
  try {
    await API.archive(context.account_id, unit, row, controller.signal);
    const persisted = await API.read(
      context.account_id,
      row.id,
      controller.signal
    );
    const confirmed = decodeResource(persisted.resource, context, unit, kind);
    if (!['retired', 'cancelled'].includes(confirmed.state))
      throw new Error('Resource archive readback mismatch');
    if (
      turn !== epoch ||
      context !== session.state.context ||
      unit !== props.unitId ||
      kind !== props.kind ||
      !allowed.value
    )
      return;
    feedback.value = 'saved';
    await read();
  } catch (error) {
    if (turn === epoch) feedback.value = errorStatus(error);
  } finally {
    busy.value = false;
  }
};
onBeforeUnmount(() => {
  epoch += 1;
  controller?.abort();
  result.value = null;
  keys.clear();
});
const canExport = computed(
  () =>
    allowed.value &&
    ['ready', 'empty'].includes(status.value) &&
    appliedFilters.value?.query === query.value &&
    appliedFilters.value?.state === stateFilter.value &&
    appliedFilters.value?.inventory === JSON.stringify(inventoryFilters())
);
const exportResource = async (format, template = false) => {
  if (!canExport.value || busy.value) return;
  const context = session.state.context;
  const turn = epoch;
  busy.value = true;
  try {
    const blob = await API.export(
      context.account_id,
      {
        unit_id: props.unitId,
        resource_kind: props.kind,
        ...(query.value ? { query: query.value } : {}),
        ...(stateFilter.value ? { state: stateFilter.value } : {}),
        ...(props.kind === 'asset' ? inventoryFilters() : {}),
        ...(format === 'xlsx' ? { file_format: format } : {}),
        ...(template ? { template: 'true' } : {}),
      },
      controller.signal
    );
    if (turn !== epoch || context !== session.state.context || !allowed.value)
      return;
    const href = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = href;
    link.download = template
      ? 'modelo-equipamentos.xlsx'
      : `${props.kind}.${format}`;
    link.click();
    window.setTimeout(() => URL.revokeObjectURL(href), 1000);
  } catch {
    if (turn === epoch) feedback.value = 'error';
  } finally {
    if (turn === epoch) busy.value = false;
  }
};
const exportCsv = () => exportResource('csv');
const openStock = row => {
  stockMovement.value = { row, direction: 'entry', quantity: 1, reason: '' };
};
const saveStock = async () => {
  if (!stockMovement.value || busy.value || !allowed.value) return;
  const { row, direction, quantity, reason } = stockMovement.value;
  const context = session.state.context;
  const unit = props.unitId;
  const signature = JSON.stringify([
    row.id,
    row.lock_version,
    direction,
    quantity,
    reason,
  ]);
  if (!keys.has(signature)) keys.set(signature, newRequestKey());
  busy.value = true;
  try {
    const resultData = await API.moveStock(
      context.account_id,
      unit,
      row,
      { direction, quantity, reason },
      keys.get(signature),
      controller.signal
    );
    if (
      context !== session.state.context ||
      unit !== props.unitId ||
      !allowed.value
    )
      return;
    if (
      resultData.applied !== true ||
      resultData.account_id !== context.account_id
    )
      throw new Error('Invalid stock acknowledgement');
    stockMovement.value = null;
    await readCategories();
    await read();
    selectedAsset.value = row.id;
  } catch {
    if (context === session.state.context && unit === props.unitId)
      feedback.value = 'error';
  } finally {
    busy.value = false;
  }
};
const assetCards = computed(() => [
  { key: 'total', tone: 'blue', value: facetSummary.value?.total ?? null },
  ...[
    ['active', 'teal'],
    ['inactive', 'amber'],
    ['retired', 'iris'],
  ].map(([key, tone]) => ({
    key,
    tone,
    value: facetSummary.value ? facetSummary.value.by_state[key] || 0 : null,
  })),
]);
const indicatorToneClasses = {
  blue: 'border-sky-200 bg-sky-100 text-sky-900 dark:border-sky-800 dark:bg-sky-950 dark:text-sky-200',
  teal: 'border-emerald-200 bg-emerald-100 text-emerald-900 dark:border-emerald-800 dark:bg-emerald-950 dark:text-emerald-200',
  amber:
    'border-amber-200 bg-amber-100 text-amber-900 dark:border-amber-800 dark:bg-amber-950 dark:text-amber-200',
  iris: 'border-violet-200 bg-violet-100 text-violet-900 dark:border-violet-800 dark:bg-violet-950 dark:text-violet-200',
  rose: 'border-rose-200 bg-rose-100 text-rose-900 dark:border-rose-800 dark:bg-rose-950 dark:text-rose-200',
};
const inventoryCards = computed(() => {
  const summary = inventorySummary.value;
  if (!summary) return [];
  const amount = new Intl.NumberFormat('pt-BR', {
    style: 'currency',
    currency: 'BRL',
  });
  return [
    { key: 'physical_total', tone: 'blue', value: summary.physical_units },
    ...[
      ['in_use', 'blue'],
      ['available', 'teal'],
      ['stock', 'iris'],
      ['maintenance', 'amber'],
      ['missing', 'rose'],
    ].map(([key, tone]) => ({
      key,
      tone,
      value: summary.by_status[key] || 0,
    })),
    {
      key: 'operationally_inactive',
      tone: 'amber',
      value: summary.by_status.inactive || 0,
      operational: 'inactive',
    },
    {
      key: 'without_status',
      tone: 'amber',
      value: summary.without_status ?? 0,
    },
    {
      key: 'asset_value',
      tone: 'teal',
      value: 0,
      displayValue: amount.format(Number(summary.total_value)),
    },
  ];
});
const indicatorCards = computed(() => [
  ...assetCards.value.map(card => ({
    ...card,
    label: t(`JRC_SERVICE_DESK.REPORT_EXPERIENCE.asset_${card.key}`),
    state: card.key === 'total' ? '' : card.key,
  })),
  ...inventoryCards.value.map(card => ({
    ...card,
    label: catalogLabel(card.key),
    operational:
      card.operational || (assetStatuses.includes(card.key) ? card.key : ''),
    slice: ['physical_total', 'asset_value', 'without_status'].includes(
      card.key
    )
      ? card.key
      : '',
  })),
]);
const isIndicatorActive = card =>
  stateFilter.value === (card.state || '') &&
  operationalFilter.value === (card.operational || '') &&
  inventorySlice.value === (card.slice || '');
const selectIndicator = card => {
  const reset = isIndicatorActive(card);
  stateFilter.value = reset ? '' : card.state || '';
  operationalFilter.value = reset ? '' : card.operational || '';
  inventorySlice.value = reset ? '' : card.slice || '';
  applyFilters();
};
defineExpose({ canExport, exportCsv });
</script>

<template>
  <section
    class="grid gap-4"
    :class="kind === 'asset' && 'grid-cols-[minmax(0,1fr)]'"
  >
    <p v-if="!unitId" class="text-sm">
      {{ t('JRC_SERVICE_DESK.R3.select_unit') }}
    </p>
    <template v-else>
      <div
        v-if="kind === 'asset' && allowed"
        class="grid grid-cols-2 gap-2 sm:grid-cols-4 xl:grid-cols-6"
      >
        <button
          v-for="card in indicatorCards"
          :key="card.key"
          type="button"
          :aria-pressed="isIndicatorActive(card)"
          class="grid min-w-0 content-between gap-1 rounded-lg border px-3 py-2 text-start hover:brightness-95 focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 aria-pressed:ring-2 aria-pressed:ring-inset aria-pressed:ring-current"
          :class="indicatorToneClasses[card.tone]"
          @click="selectIndicator(card)"
        >
          <span class="text-xs">{{ card.label }}</span>
          <strong class="break-words text-base tabular-nums">{{
            card.displayValue ?? card.value ?? '—'
          }}</strong>
        </button>
      </div>
      <section
        v-if="kind === 'asset' && allowed"
        class="grid gap-4 rounded-xl border border-n-weak bg-n-solid-1 p-4"
      >
        <div class="flex flex-wrap items-center justify-between gap-3">
          <h3 class="font-semibold">{{ catalogLabel('categories') }}</h3>
          <Button
            v-if="canManageCategories"
            icon="i-lucide-plus"
            variant="outline"
            :label="catalogLabel('new_category')"
            @click="openCategory()"
          />
          <Button
            v-if="canManageCategories"
            type="button"
            icon="i-lucide-upload"
            variant="outline"
            :label="catalogLabel('import')"
            @click="importOpen = !importOpen"
          />
        </div>
        <div class="grid gap-2 sm:grid-cols-2 lg:grid-cols-4">
          <button
            type="button"
            :aria-pressed="!categoryFilter"
            class="rounded-lg border border-n-weak p-3 text-start aria-pressed:border-n-blue-8 aria-pressed:bg-n-blue-2"
            @click="chooseCategory('')"
          >
            {{ catalogLabel('all') }}
          </button>
          <button
            v-for="row in categories.filter(
              item => item.active || canManageCategories
            )"
            :key="row.id"
            type="button"
            :aria-pressed="categoryFilter === row.id"
            class="grid gap-1 rounded-lg border border-n-weak p-3 text-start aria-pressed:border-n-blue-8 aria-pressed:bg-n-blue-2"
            @click="chooseCategory(row.id)"
          >
            <span
              :class="[
                categoryIcons[row.icon] || categoryIcons.box,
                categoryColors[row.color] || categoryColors.blue,
              ]"
              class="size-5"
              aria-hidden="true"
            />
            <span class="font-medium">{{ row.name }}</span>
            <span v-if="row.parent_id" class="text-xs text-n-slate-11">{{
              categories.find(parent => parent.id === row.parent_id)?.name
            }}</span>
            <span class="text-xs text-n-slate-11">{{
              catalogLabel('category_count', {
                count: row.count,
                used: row.in_use,
                stock: row.stock,
              })
            }}</span>
          </button>
        </div>
        <div
          v-if="currentCategory && canManageCategories"
          class="flex flex-wrap gap-2"
        >
          <Button
            variant="outline"
            :label="catalogLabel('add_field')"
            icon="i-lucide-plus"
            @click="openCategory(currentCategory, true)"
          />
          <Button
            variant="ghost"
            :label="catalogLabel('edit_category')"
            @click="openCategory(currentCategory)"
          />
        </div>
        <details v-if="currentCategory && customInputs(currentCategory).length">
          <summary>{{ catalogLabel('columns') }}</summary>
          <div class="mt-2 flex flex-wrap gap-3">
            <label
              v-for="field in customInputs(currentCategory)"
              :key="field.key"
              class="flex items-center gap-2 text-sm"
            >
              <input
                type="checkbox"
                :checked="listedFields.includes(field)"
                @change="toggleColumn(field, $event.target.checked)"
              />
              {{ field.name }}
            </label>
          </div>
        </details>
        <AssetCategoryEditor
          v-if="categoryEditor && !formOpen"
          :category="categoryEditor.row"
          :categories="categories"
          :start-field="categoryEditor.startField"
          :busy="busy"
          @save="saveCategory"
          @cancel="categoryEditor = null"
        />
      </section>
      <ServiceDeskDialog
        v-if="categoryEditor && formOpen"
        open
        :busy="busy"
        :title="catalogLabel('fields')"
        @close="categoryEditor = null"
      >
        <AssetCategoryEditor
          :category="categoryEditor.row"
          :categories="categories"
          :start-field="categoryEditor.startField"
          :busy="busy"
          @save="saveCategory"
          @cancel="categoryEditor = null"
        />
      </ServiceDeskDialog>
      <AssetImportPanel
        v-if="kind === 'asset' && importOpen && canManageCategories"
        :account-id="session.state.context.account_id"
        :unit-id="unitId"
        :categories="categories"
        @close="importOpen = false"
        @imported="
          readCategories();
          read();
        "
      />
      <form
        class="flex flex-wrap items-center gap-3 rounded-2xl border border-blue-200 bg-blue-50/70 p-4 dark:border-n-weak dark:bg-n-solid-2"
        novalidate
        @submit.prevent="submitSearch"
      >
        <input
          v-model.trim="query"
          maxlength="200"
          class="min-w-0 flex-1 rounded-xl border border-n-weak bg-n-solid-1 p-2.5"
          :placeholder="t('JRC_SERVICE_DESK.REPORT_EXPERIENCE.asset_search')"
          :aria-label="t('JRC_SERVICE_DESK.COMMON.search')"
        />
        <select
          v-model="stateFilter"
          class="w-full rounded-xl border border-n-weak bg-n-solid-1 p-2.5 sm:w-48"
          :aria-label="t('JRC_SERVICE_DESK.FIELDS.status')"
        >
          <option value="">
            {{ t('JRC_SERVICE_DESK.REPORT_EXPERIENCE.all_states') }}
          </option>
          <option
            v-for="value in resourceStates[kind]"
            :key="value"
            :value="value"
          >
            {{ t(`JRC_SERVICE_DESK.R3.states.${value}`) }}
          </option>
        </select>
        <select
          v-if="kind === 'asset'"
          v-model="operationalFilter"
          :aria-label="catalogLabel('operational_status')"
          class="rounded-xl border border-n-weak bg-n-solid-1 p-2.5"
        >
          <option value="">{{ catalogLabel('all_operational') }}</option>
          <option v-for="value in assetStatuses" :key="value" :value="value">
            {{ catalogLabel(value) }}
          </option>
        </select>
        <label
          v-for="field in filterFields"
          :key="field.key"
          class="grid gap-1 text-sm"
        >
          {{ field.name }}
          <input
            :value="customFilters[field.key] || ''"
            maxlength="400"
            @input="
              $event.target.value
                ? (customFilters[field.key] = $event.target.value)
                : delete customFilters[field.key]
            "
          />
        </label>
        <details v-if="kind === 'asset'" class="basis-full">
          <summary>{{ catalogLabel('more_filters') }}</summary>
          <div class="mt-2 grid gap-2 sm:grid-cols-3">
            <label
              v-for="key in ['manufacturer', 'model', 'location']"
              :key="key"
              class="grid gap-1 text-sm"
            >
              {{ t(`JRC_SERVICE_DESK.R3.details.${key}`) }}
              <input v-model="stockFilters[key]" maxlength="200" />
            </label>
            <label
              v-for="key in ['purchase_from', 'purchase_to']"
              :key="key"
              class="grid gap-1 text-sm"
            >
              {{ catalogLabel(key) }}
              <input v-model="stockFilters[key]" type="date" />
            </label>
            <Lookup
              v-model="stockFilters.owner_account_user_id"
              resource="assignees"
              :unit-id="unitId"
              :label="catalogLabel('owner')"
            />
            <CompanyPicker
              v-if="mayChooseCompany"
              v-model="stockFilters.company_id"
              :account-id="session.state.context.account_id"
            />
          </div>
        </details>
        <p
          v-if="kind === 'asset' && invalidDates"
          role="alert"
          class="basis-full text-sm text-n-ruby-11"
        >
          {{ catalogLabel('invalid_purchase_period') }}
        </p>
        <div
          v-if="kind === 'asset' && filteredFieldLabels.length"
          class="flex basis-full flex-wrap gap-2 text-xs"
        >
          <span
            v-for="(item, index) in filteredFieldLabels"
            :key="index"
            class="rounded bg-n-blue-2 px-2 py-1"
          >
            {{ item }}
          </span>
        </div>
        <Button type="submit" :label="t('JRC_SERVICE_DESK.COMMON.search')" />
        <Button
          v-if="kind === 'asset'"
          type="button"
          variant="ghost"
          :label="catalogLabel('clear_filters')"
          @click="clearFilters"
        />
        <Button
          type="button"
          variant="outline"
          icon="i-lucide-download"
          :disabled="!canExport || busy"
          :label="t('JRC_SERVICE_DESK.COMPLETION.export')"
          @click="exportCsv"
        />
        <Button
          v-if="kind === 'asset'"
          type="button"
          variant="outline"
          icon="i-lucide-download"
          :disabled="!canExport || busy"
          :label="catalogLabel('export_excel')"
          @click="exportResource('xlsx')"
        />
        <Button
          v-if="kind === 'asset' && currentCategory"
          type="button"
          variant="outline"
          :disabled="!canExport || busy"
          :label="catalogLabel('download_template')"
          @click="exportResource('xlsx', true)"
        />
        <Button
          v-if="allowed"
          type="button"
          variant="outline"
          :label="
            kind === 'asset'
              ? t('JRC_SERVICE_DESK.REPORT_EXPERIENCE.new_asset')
              : t('JRC_SERVICE_DESK.R3.create_resource')
          "
          icon="i-lucide-plus"
          @click="begin(null)"
        />
      </form>
      <component
        :is="kind === 'asset' ? ServiceDeskDialog : 'div'"
        v-if="formOpen"
        v-bind="
          kind === 'asset'
            ? {
                open: true,
                busy,
                title: editing
                  ? t('JRC_SERVICE_DESK.COMMON.edit') + ' · ' + editing.name
                  : t('JRC_SERVICE_DESK.REPORT_EXPERIENCE.new_asset'),
              }
            : {}
        "
        @close="formOpen = false"
      >
        <form
          class="grid gap-4 rounded-2xl border border-blue-200 bg-n-solid-1 p-5 md:grid-cols-2"
          :novalidate="kind === 'asset'"
          @submit.prevent="submitResourceForm"
        >
          <div
            v-if="kind === 'asset'"
            class="flex flex-wrap gap-2 border-b border-n-weak pb-3 md:col-span-2"
            role="group"
            :aria-label="catalogLabel('asset_form_sections')"
          >
            <button
              v-for="tab in assetFormTabs"
              :key="tab"
              type="button"
              class="rounded-lg px-3 py-2 text-sm font-medium text-n-slate-11 hover:bg-n-alpha-2 aria-pressed:bg-n-blue-3 aria-pressed:text-n-blue-11"
              :aria-pressed="assetFormTab === tab"
              @click="assetFormTab = tab"
            >
              {{ catalogLabel('asset_form_' + tab) }}
            </button>
          </div>
          <div
            v-show="kind !== 'asset' || assetFormTab === 'general'"
            data-asset-section="general"
            class="grid items-start gap-4 md:col-span-2 md:grid-cols-2"
          >
            <template v-if="kind === 'asset'">
              <label class="grid gap-1 text-sm">
                {{ catalogLabel('category') }}
                <select
                  v-model="fields.asset_category_id"
                  :aria-label="catalogLabel('category')"
                  :required="!editing && categories.some(item => item.active)"
                  :disabled="
                    Boolean(
                      editing?.asset_category_id &&
                        Object.keys(editing.custom_values).length
                    )
                  "
                  @change="fields.custom_values = {}"
                >
                  <option value="">{{ catalogLabel('none') }}</option>
                  <option
                    v-for="row in categories.filter(
                      item =>
                        item.active || item.id === fields.asset_category_id
                    )"
                    :key="row.id"
                    :value="row.id"
                  >
                    {{ row.name }}
                  </option>
                </select>
              </label>
              <label class="grid gap-1 text-sm">
                {{ catalogLabel('operational_status') }}
                <select v-model="fields.operational_status">
                  <option v-if="!statusTargets" value="">
                    {{ catalogLabel('none') }}
                  </option>
                  <option
                    v-for="value in formStatuses"
                    :key="value"
                    :value="value"
                  >
                    {{ catalogLabel(value) }}
                  </option>
                </select>
              </label>
              <label
                v-if="formCategory?.tracking !== 'individual' && !editing"
                class="grid gap-1 text-sm"
              >
                {{ catalogLabel('quantity') }}
                <input
                  v-model.number="fields.physical_quantity"
                  type="number"
                  min="1"
                  max="1000000"
                  required
                />
              </label>
            </template>
            <label
              >{{ t('JRC_SERVICE_DESK.FIELDS.title')
              }}<input
                v-model="fields.name"
                name="asset-name"
                required
                maxlength="255"
                class="block w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
            /></label>
            <label v-if="!editing"
              >{{ t('JRC_SERVICE_DESK.R3.code')
              }}<input
                v-model="fields.code"
                maxlength="80"
                class="block w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
            /></label>
            <label
              >{{ t('JRC_SERVICE_DESK.FIELDS.description')
              }}<textarea
                v-model="fields.description"
                maxlength="20000"
                class="block w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
              />
            </label>
            <div v-if="mayChooseCompany" class="grid gap-1">
              <span class="text-sm">{{
                t('JRC_SERVICE_DESK.FIELDS.company_id')
              }}</span
              ><CompanyPicker
                :key="`${unitId}:${session.state.context?.user_id}`"
                :model-value="fields.company_id || null"
                :disabled="busy"
                @update:model-value="
                  fields.company_id = $event ? String($event) : ''
                "
              />
            </div>
            <Lookup
              v-model="fields.owner_account_user_id"
              resource="assignees"
              :unit-id="unitId"
              :label="t('JRC_SERVICE_DESK.R3.owner')"
              :disabled="busy"
            />
            <label
              >{{ t('JRC_SERVICE_DESK.R3.ticket_links')
              }}<input
                v-model="fields.ticket_ids"
                class="block w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
            /></label>
            <label
              >{{ t('JRC_SERVICE_DESK.FIELDS.priority')
              }}<select
                v-model="fields.priority"
                class="block w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
              >
                <option
                  v-for="value in ['low', 'normal', 'high', 'critical']"
                  :key="value"
                  :value="value"
                >
                  {{ t(`JRC_SERVICE_DESK.R3.priority.${value}`) }}
                </option>
              </select></label
            >
            <label v-if="editing"
              >{{ t('JRC_SERVICE_DESK.FIELDS.status')
              }}<select
                v-model="fields.state"
                class="block w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
              >
                <option
                  v-for="value in [
                    editing.state,
                    ...(resourceTransitions[editing.state] || []),
                  ]"
                  :key="value"
                  :value="value"
                >
                  {{ t(`JRC_SERVICE_DESK.R3.states.${value}`) }}
                </option>
              </select></label
            >
            <template v-if="kind === 'change'">
              <label
                >{{ t('JRC_SERVICE_DESK.R3.approval_reference')
                }}<input
                  v-model="fields.approval_id"
                  inputmode="numeric"
                  class="block w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
              /></label>
              <label
                >{{ t('JRC_SERVICE_DESK.R3.planned_start')
                }}<input
                  v-model="fields.planned_start_at"
                  type="datetime-local"
                  class="block w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
              /></label>
              <label
                >{{ t('JRC_SERVICE_DESK.R3.planned_end')
                }}<input
                  v-model="fields.planned_end_at"
                  type="datetime-local"
                  class="block w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
              /></label>
              <label
                v-for="field in changeFields"
                :key="field"
                class="grid gap-1 text-sm"
                >{{ t(`JRC_SERVICE_DESK.R3.details.${field}`)
                }}<textarea
                  v-model="fields[field]"
                  maxlength="4000"
                  class="block w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
                />
              </label>
            </template>
          </div>
          <div
            v-if="kind === 'asset'"
            v-show="assetFormTab === 'technical'"
            data-asset-section="technical"
            class="grid items-start gap-4 md:col-span-2 md:grid-cols-2"
          >
            <AssetFieldInput
              v-for="field in editableAssetFields(formCategory)"
              :key="field.key"
              :field="field"
              :model-value="
                fields.custom_values[field.key] ??
                (editing ? undefined : field.default)
              "
              :enforce-required="
                !editing || Object.hasOwn(fields.custom_values, field.key)
              "
              @update:model-value="fields.custom_values[field.key] = $event"
            />
            <Button
              v-if="formCategory && canManageCategories"
              type="button"
              variant="outline"
              :label="catalogLabel('add_field')"
              icon="i-lucide-plus"
              @click="openCategory(formCategory, true)"
            />
            <fieldset
              v-for="group in assetSections"
              :key="group.title"
              class="grid gap-3 rounded-lg border border-n-weak p-4 sm:grid-cols-2 md:col-span-2 xl:grid-cols-3"
            >
              <legend class="px-1 text-sm font-semibold">
                {{ t(`JRC_SERVICE_DESK.R3.inventory.${group.title}`) }}
              </legend>
              <label
                v-for="field in group.fields"
                :key="field"
                class="grid gap-1 text-sm"
                >{{ t(`JRC_SERVICE_DESK.R3.details.${field}`)
                }}<input
                  v-model="fields.inventory[field]"
                  :type="assetDates.includes(field) ? 'date' : 'text'"
                  :maxlength="assetDates.includes(field) ? undefined : 4000"
                  class="block w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
              /></label>
            </fieldset>
          </div>
          <div class="flex gap-2">
            <Button
              type="submit"
              :disabled="busy"
              :label="t('JRC_SERVICE_DESK.COMMON.save')"
            /><Button
              type="button"
              variant="outline"
              :disabled="busy"
              :label="t('JRC_SERVICE_DESK.COMMON.cancel')"
              @click="formOpen = false"
            />
          </div>
        </form>
        <p
          v-if="kind === 'asset' && feedback"
          role="status"
          class="mt-3 text-sm"
        >
          {{ labels.feedback[feedback] || labels.feedback.error }}
        </p>
      </component>
      <Pagination
        v-if="kind === 'asset' && result?.meta.total"
        class="rounded-xl border border-n-weak bg-n-solid-1"
        numbered
        :current-page="page"
        :items-per-page="20"
        :total-items="result.meta.total"
        @update:current-page="page = $event"
      />
      <div
        v-if="kind === 'asset' && result"
        class="min-w-0 overflow-x-auto rounded-2xl border border-blue-200 bg-n-solid-1 shadow-sm dark:border-n-weak"
      >
        <table class="w-full min-w-[800px] text-sm">
          <thead
            class="bg-gradient-to-r from-blue-100 to-sky-50 text-start dark:from-n-solid-2 dark:to-n-solid-2"
          >
            <tr>
              <th
                v-for="field in [
                  'title',
                  'code',
                  ...assetTableFields,
                  'status',
                  'priority',
                  'actions',
                ]"
                :key="field"
                class="px-4 py-3 text-start"
              >
                {{
                  t(`JRC_SERVICE_DESK.REPORT_EXPERIENCE.asset_columns.${field}`)
                }}
              </th>
              <th v-for="field in listedFields" :key="field.key">
                {{ field.name }}
              </th>
            </tr>
            <tr class="border-t border-n-weak bg-n-solid-1">
              <th
                v-for="(field, index) in tableFilterFields"
                :key="field"
                class="px-2 py-2"
              >
                <input
                  v-model.trim="stockFilters[field]"
                  :aria-label="
                    t(
                      `JRC_SERVICE_DESK.REPORT_EXPERIENCE.asset_columns.${index ? field : 'title'}`
                    )
                  "
                  :placeholder="catalogLabel('column_filter')"
                  class="w-full min-w-20 rounded border border-n-weak bg-n-solid-1 px-2 py-1 text-xs font-normal"
                  maxlength="200"
                  @keydown.enter.prevent="applyFilters"
                />
              </th>
              <th class="px-2 py-2">
                <select
                  v-model="stateFilter"
                  :aria-label="t('JRC_SERVICE_DESK.FIELDS.status')"
                  class="w-full rounded border border-n-weak bg-n-solid-1 px-1 py-1 text-xs font-normal"
                  @change="applyFilters"
                >
                  <option value="">{{ catalogLabel('all_values') }}</option>
                  <option
                    v-for="value in resourceStates.asset"
                    :key="value"
                    :value="value"
                  >
                    {{ t(`JRC_SERVICE_DESK.R3.states.${value}`) }}
                  </option>
                </select>
              </th>
              <th class="px-2 py-2">
                <select
                  v-model="stockFilters.priority"
                  :aria-label="t('JRC_SERVICE_DESK.FIELDS.priority')"
                  class="w-full rounded border border-n-weak bg-n-solid-1 px-1 py-1 text-xs font-normal"
                  @change="applyFilters"
                >
                  <option value="">{{ catalogLabel('all_values') }}</option>
                  <option
                    v-for="value in ['low', 'normal', 'high', 'critical']"
                    :key="value"
                    :value="value"
                  >
                    {{ t(`JRC_SERVICE_DESK.R3.priority.${value}`) }}
                  </option>
                </select>
              </th>
              <th class="px-2 py-2">
                <Button
                  type="button"
                  size="sm"
                  variant="outline"
                  :label="catalogLabel('column_filter')"
                  @click="applyFilters"
                />
              </th>
              <th
                v-for="field in listedFields"
                :key="field.key"
                class="px-2 py-2"
              >
                <input
                  v-if="field.filterable"
                  :value="customFilters[field.key] || ''"
                  :aria-label="field.name"
                  :placeholder="catalogLabel('column_filter')"
                  class="w-full rounded border border-n-weak bg-n-solid-1 px-2 py-1 text-xs font-normal"
                  maxlength="400"
                  @input="
                    $event.target.value
                      ? (customFilters[field.key] = $event.target.value)
                      : delete customFilters[field.key]
                  "
                  @keydown.enter.prevent="applyFilters"
                />
              </th>
            </tr>
          </thead>
          <tbody>
            <tr
              v-for="row in result.items"
              :key="row.id"
              class="border-t border-n-weak hover:bg-blue-50/60 dark:hover:bg-n-solid-2"
            >
              <td class="px-4 py-4">
                <button
                  type="button"
                  class="flex items-center gap-3 text-start font-semibold text-n-blue-11"
                  @click="selectedAsset = row.id"
                >
                  <span
                    aria-hidden="true"
                    class="i-lucide-monitor size-6 shrink-0"
                  />{{ row.name }}
                </button>
              </td>
              <td class="px-4 py-4">
                <span
                  class="rounded-lg bg-blue-50 px-2 py-1 font-mono text-xs text-blue-900"
                  >{{ row.code }}</span
                >
              </td>
              <td
                v-for="field in assetTableFields"
                :key="field"
                class="px-4 py-4"
              >
                {{
                  row.details[field] || t('JRC_SERVICE_DESK.COMMON.no_value')
                }}
              </td>
              <td
                v-for="field in listedFields"
                :key="field.key"
                class="px-3 py-2"
              >
                {{ row.custom_values[field.key] ?? '—' }}
              </td>
              <td class="px-4 py-4">
                <span
                  class="whitespace-nowrap rounded-full px-3 py-1 text-xs font-semibold"
                  :class="
                    {
                      active: 'bg-emerald-100 text-emerald-800',
                      inactive: 'bg-amber-100 text-amber-900',
                      retired: 'bg-violet-100 text-violet-800',
                    }[row.state]
                  "
                  >{{ t(`JRC_SERVICE_DESK.R3.states.${row.state}`) }}</span
                >
              </td>
              <td class="px-4 py-4">
                <span
                  class="rounded-full px-3 py-1 text-xs font-semibold"
                  :class="
                    ['high', 'critical'].includes(row.priority)
                      ? 'bg-rose-100 text-rose-800'
                      : 'bg-blue-100 text-blue-800'
                  "
                  >{{ t(`JRC_SERVICE_DESK.R3.priority.${row.priority}`) }}</span
                >
              </td>
              <td class="px-4 py-4">
                <div class="flex gap-2">
                  <Button
                    size="sm"
                    variant="ghost"
                    icon="i-lucide-eye"
                    :aria-label="t('JRC_SERVICE_DESK.COMMON.preview')"
                    @click="selectedAsset = row.id"
                  /><Button
                    v-if="row.permissions.update && row.state !== 'retired'"
                    size="sm"
                    variant="ghost"
                    icon="i-lucide-pencil"
                    :aria-label="t('JRC_SERVICE_DESK.COMMON.edit')"
                    @click="begin(row)"
                  />
                </div>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
      <component
        :is="kind === 'asset' ? ServiceDeskDialog : 'div'"
        v-for="row in (result?.items || []).filter(
          item => kind !== 'asset' || selectedAsset === item.id
        )"
        :key="row.id"
        v-bind="kind === 'asset' ? { open: true, title: row.name, busy } : {}"
        @close="closeAsset"
      >
        <article
          class="grid gap-2 rounded-lg border border-n-weak bg-n-solid-1 p-4"
        >
          <h3 v-if="kind !== 'asset'" class="font-semibold">{{ row.name }}</h3>
          <p class="text-sm">
            {{ t(`JRC_SERVICE_DESK.R3.states.${row.state}`) }}
          </p>
          <p class="text-sm whitespace-pre-wrap">{{ row.description }}</p>
          <AssetFilesPanel
            v-if="kind === 'asset' && row.asset_category_id"
            :account-id="session.state.context.account_id"
            :asset="row"
            :fields="assetFileFields(row)"
          />
          <dl class="grid gap-2 sm:grid-cols-2 text-sm">
            <div v-if="kind === 'asset'">
              <dt>{{ catalogLabel('quantity') }}</dt>
              <dd>{{ row.physical_quantity }}</dd>
            </div>
            <div v-if="kind === 'asset' && row.operational_status">
              <dt>{{ catalogLabel('operational_status') }}</dt>
              <dd>{{ catalogLabel(row.operational_status) }}</dd>
            </div>
            <div
              v-for="field in customInputs(
                categories.find(item => item.id === row.asset_category_id)
              )"
              :key="field.key"
            >
              <dt>{{ field.name }}</dt>
              <dd class="whitespace-pre-wrap break-words">
                {{ row.custom_values[field.key] ?? '—' }}
              </dd>
            </div>
            <div>
              <dt class="text-xs text-n-slate-11">
                {{ t('JRC_SERVICE_DESK.FIELDS.code') }}
              </dt>
              <dd class="break-words">{{ row.code }}</dd>
            </div>
            <div>
              <dt class="text-xs text-n-slate-11">
                {{ t('JRC_SERVICE_DESK.FIELDS.priority') }}
              </dt>
              <dd>{{ t(`JRC_SERVICE_DESK.R3.priority.${row.priority}`) }}</dd>
            </div>
            <div v-if="row.planned_start_at">
              <dt class="text-xs text-n-slate-11">
                {{ t('JRC_SERVICE_DESK.R3.planned_start') }}
              </dt>
              <dd>{{ row.planned_start_at }}</dd>
            </div>
            <div v-if="row.planned_end_at">
              <dt class="text-xs text-n-slate-11">
                {{ t('JRC_SERVICE_DESK.R3.planned_end') }}
              </dt>
              <dd>{{ row.planned_end_at }}</dd>
            </div>
            <div
              v-for="key in (kind === 'asset'
                ? assetFields
                : changeFields
              ).filter(field => row.details[field])"
              :key="key"
            >
              <dt class="text-xs text-n-slate-11">
                {{ t(`JRC_SERVICE_DESK.R3.details.${key}`) }}
              </dt>
              <dd class="whitespace-pre-wrap break-words">
                {{ row.details[key] }}
              </dd>
            </div>
          </dl>
          <p v-if="kind === 'change'" class="text-xs text-n-slate-11">
            {{ t('JRC_SERVICE_DESK.EXPERIENCE.change_execution_notice') }}
          </p>
          <div
            v-if="kind === 'asset' && row.ticket_ids.length"
            class="flex flex-wrap items-center gap-2 text-sm"
          >
            <span>{{ catalogLabel('linked_tickets') }}</span>
            <RouterLink
              v-for="id in row.ticket_ids"
              :key="id"
              class="text-n-blue-11 underline"
              :to="{
                name: serviceDeskRouteName('detail'),
                params: { accountId: row.account_id, ticketId: id },
              }"
            >
              #{{ id }}
            </RouterLink>
          </div>
          <div class="flex gap-2">
            <Button
              v-if="
                kind === 'asset' &&
                row.permissions.update &&
                row.state !== 'retired' &&
                ['quantity', 'both'].includes(
                  categories.find(
                    category => category.id === row.asset_category_id
                  )?.tracking
                )
              "
              size="sm"
              variant="outline"
              :label="catalogLabel('stock_movement')"
              @click="openStock(row)"
            />
            <Button
              v-if="
                row.permissions.update &&
                !['completed', 'cancelled', 'retired'].includes(row.state)
              "
              size="sm"
              :disabled="busy"
              :label="t('JRC_SERVICE_DESK.COMMON.edit')"
              @click="begin(row)"
            /><Button
              v-if="
                row.permissions.destroy &&
                !['completed', 'cancelled', 'retired'].includes(row.state)
              "
              size="sm"
              variant="outline"
              :disabled="busy"
              :label="t('JRC_SERVICE_DESK.R3.archive_resource')"
              @click="archive(row)"
            />
          </div>
          <form
            v-if="stockMovement?.row.id === row.id"
            class="flex flex-wrap items-end gap-2"
            @submit.prevent="saveStock"
          >
            <select
              v-model="stockMovement.direction"
              :aria-label="catalogLabel('stock_movement')"
            >
              <option value="entry">{{ catalogLabel('stock_entry') }}</option>
              <option value="exit">{{ catalogLabel('stock_exit') }}</option>
            </select>
            <label class="grid gap-1"
              >{{ catalogLabel('quantity')
              }}<input
                v-model.number="stockMovement.quantity"
                type="number"
                min="1"
                :max="
                  stockMovement.direction === 'exit'
                    ? row.physical_quantity
                    : 1000000
                "
                required
            /></label>
            <label class="grid gap-1"
              >{{ catalogLabel('reason')
              }}<input
                v-model.trim="stockMovement.reason"
                :aria-label="catalogLabel('reason')"
                required
                maxlength="400"
            /></label>
            <Button
              type="submit"
              :is-loading="busy"
              :label="catalogLabel('save')"
            />
            <Button
              variant="ghost"
              :label="catalogLabel('cancel')"
              @click="stockMovement = null"
            />
          </form>
          <details>
            <summary class="text-sm">
              {{ t('JRC_SERVICE_DESK.R3.resource_history') }}
            </summary>
            <p
              v-for="(entry, index) in row.history"
              :key="index"
              class="text-xs"
            >
              {{ entry.occurred_at }}
              {{
                entry.action === 'stock_moved'
                  ? catalogLabel('stock_movement')
                  : t(`JRC_SERVICE_DESK.R3.history.${entry.action}`)
              }}
              <span v-if="entry.action === 'stock_moved'">
                {{
                  catalogLabel('stock_history', {
                    before: entry.attributes?.before,
                    after: entry.attributes?.after,
                    reason: entry.attributes?.reason,
                  })
                }}
              </span>
            </p>
          </details>
        </article>
      </component>
      <State v-if="status !== 'ready'" :status="status" retry @retry="read" />
      <Pagination
        v-if="kind !== 'asset' && result?.meta.total"
        :current-page="page"
        :items-per-page="20"
        :total-items="result.meta.total"
        @update:current-page="page = $event"
      />
      <p v-if="feedback" role="status" class="text-sm">
        {{ labels.feedback[feedback] || labels.feedback.error }}
      </p>
    </template>
  </section>
</template>
