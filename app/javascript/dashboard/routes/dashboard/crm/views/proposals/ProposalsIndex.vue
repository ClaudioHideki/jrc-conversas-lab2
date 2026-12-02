<script setup>
import { accountMembershipAccess } from 'dashboard/helper/accountMembershipAccess';
import { useCustomerSegmentFilter } from '../../helpers/useCustomerSegmentFilter';
/* eslint-disable vue/no-bare-strings-in-template, @intlify/vue-i18n/no-raw-text */
import ApprovalGateBadge from 'dashboard/routes/dashboard/approvals/ApprovalGateBadge.vue';
import {
  computed,
  nextTick,
  onMounted,
  onBeforeUnmount,
  reactive,
  ref,
  watch,
} from 'vue';
import CompanyPicker from 'dashboard/routes/dashboard/jrcCustomers/components/CompanyPicker.vue';
import ContactPicker from 'dashboard/routes/dashboard/jrcCustomers/components/ContactPicker.vue';
import ContactCreateModal from 'dashboard/routes/dashboard/jrcCustomers/components/ContactCreateModal.vue';
import { useCustomerMaster } from 'dashboard/routes/dashboard/jrcCustomers/useCustomerMaster';
import { useFormDraft } from '../../helpers/useFormDraft';
import { useStore } from 'vuex';
import { useRoute, useRouter } from 'vue-router';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { dealsAPI, productsAPI, proposalsAPI } from 'dashboard/api/crm';
import CrmStatusBadge from '../../components/shared/CrmStatusBadge.vue';
import CrmValueDisplay from '../../components/shared/CrmValueDisplay.vue';
import CrmPageHeader from '../../components/shared/CrmPageHeader.vue';
import CrmStatCard from '../../components/shared/CrmStatCard.vue';
import ProposalRecipientDelivery from './ProposalRecipientDelivery.vue';
import ProposalFlowTabs from './ProposalFlowTabs.vue';
import CommercialGratuityFields from './CommercialGratuityFields.vue';
import { formatCrmDate } from '../../utils/dateTime';
import { crmControlClasses } from '../../crmControlClasses';
import { moneyCents, centsInput } from '../../utils/moneyCents';

const props = defineProps({ request: { type: Object, default: null } });
const emit = defineEmits(['close', 'saved']);
const store = useStore();
const route = useRoute();
const router = useRouter();
const identity = computed(() =>
  JSON.stringify([
    route.params.accountId,
    store.getters.getCurrentUserID,
    store.getters.getCurrentRole,
    store.getters.getCurrentUser?.accounts?.map(accountMembershipAccess),
  ])
);
let viewGeneration = 0;
let listGeneration = 0;
let disposed = false;
const captureContext = () => ({
  identity: identity.value,
  generation: viewGeneration,
});
const currentContext = context =>
  !disposed &&
  context.identity === identity.value &&
  context.generation === viewGeneration;
const listIdentity = ref(null);
const { t } = useI18n();
const { canAccess: hasCustomerMaster } = useCustomerMaster();
const pdfLoading = ref(false);
const savedForm = ref('');
const itemUpdateFailed = ref(false);
const proposals = computed(() =>
  listIdentity.value === identity.value
    ? store.getters['jrcCrm/proposals/allProposals'] || []
    : []
);
const loading = computed(() => store.getters['jrcCrm/proposals/isLoading']);
const error = computed(() =>
  listIdentity.value === identity.value
    ? store.getters['jrcCrm/proposals/error']
    : null
);
const isAdmin = computed(
  () => store.getters.getCurrentRole === 'administrator'
);
const agents = computed(() => store.getters['agents/getAgents'] || []);
const deals = ref([]);
const products = ref([]);
const dealId = ref('');
const origin = ref('deal');
const companyId = ref(null);
const contactId = ref(null);
const showContactForm = ref(false);
const creationItems = ref([]);
const operatingUnits = ref([]);
const businessUnitId = ref(null);
const showForm = ref(false);
const creationBody = ref(null);
const creationDialog = ref(null);
watch(
  showForm,
  visible => {
    if (visible) creationDialog.value?.showModal?.();
  },
  { flush: 'post' }
);
const openingCreation = ref(false);
const creationSection = ref('client');
const goToCreationSection = key => {
  creationSection.value = key;
  if (creationBody.value) creationBody.value.scrollTop = 0;
};
const creationDeal = computed(() =>
  deals.value.find(deal => String(deal.id) === String(dealId.value))
);
const inheritedItems = computed(() =>
  origin.value === 'deal' ? creationDeal.value?.deal_products || [] : []
);
const draftItems = computed(() => [
  ...inheritedItems.value,
  ...creationItems.value,
]);
const draftItemTotal = item =>
  Math.max(
    0,
    Number(item.quantity) * Number(item.unit_price_cents) -
      Number(item.discount_cents || 0)
  );
const draftItemsTotal = computed(() =>
  draftItems.value.reduce((total, item) => total + draftItemTotal(item), 0)
);
const saving = ref(false);
const selectedProposal = ref(null);
const editingProposal = ref(false);
const editSection = ref('client');
const detailBody = ref(null);
const proposalDialog = ref(null);
const reviewingDelivery = ref(false);
const deliveryHeading = ref(null);
const pdfPreviewUrl = ref('');
const closePdfPreview = () => {
  if (!pdfPreviewUrl.value) return;
  URL.revokeObjectURL(pdfPreviewUrl.value);
  pdfPreviewUrl.value = '';
};
const openDeliveryReview = async () => {
  reviewingDelivery.value = true;
  await nextTick();
  deliveryHeading.value?.focus();
};
const closeDeliveryReview = () => {
  if (editingProposal.value) editSection.value = 'client';
  reviewingDelivery.value = false;
  closePdfPreview();
};
const goToEditSection = key => {
  if (key === 'delivery') {
    editSection.value = key;
    openDeliveryReview();
    return;
  }
  if (reviewingDelivery.value) closeDeliveryReview();
  editSection.value = key;
  if (detailBody.value) detailBody.value.scrollTop = 0;
};
watch(
  () => Boolean(selectedProposal.value),
  visible => {
    if (visible) proposalDialog.value.showModal();
  },
  { flush: 'post' }
);
const loadingDetails = ref(false);
const itemSaving = ref(false);
const sendingChannel = ref('');
const actionWorking = ref('');
const proposalDiscount = ref('');
const itemForm = reactive({
  product_id: '',
  quantity: 1,
  unit_price: '',
  discount: '',
  commercial_gratuity: {},
});
const hasPendingItem = computed(() => Boolean(itemForm.product_id));
const canCreateProposal = computed(() =>
  origin.value === 'deal'
    ? Boolean(dealId.value)
    : Boolean(companyId.value || contactId.value)
);
const proposalForm = reactive({
  title: '',
  solution_description: '',
  implementation: '',
  monthly: '',
  has_monthly_fee: true,
  shipping: '',
  shipping_mode: 'not_applicable',
  shipping_in_installments: true,
  owner_id: '',
  payment_condition: 'cash',
  down_payment: '',
  installments_count: 1,
  valid_until: '',
  term_months: 12,
  commercial_notes: '',
  next_steps: '',
  issuer_company_name: 'Grupo JRC',
  issuer_tax_id: '',
  issuer_unit: '',
  payment_method: '',
  billing_day: '',
  first_billing_days: 0,
  taxes_included: true,
  annual_adjustment_index: 'IPCA',
  renewal_type: 'automatic',
  cancellation_penalty_percent: 0,
  follow_up_enabled: true,
  follow_up_days: 3,
});
const initialProposalForm = { ...proposalForm };
const requestedDealId = computed(() => {
  const id = props.request
    ? String(props.request.dealId ?? '')
    : route.query.dealId;
  return (props.request || route.query.new === '1') &&
    typeof id === 'string' &&
    /^[1-9]\d*$/.test(id)
    ? id
    : '';
});
const creationDraft = useFormDraft(
  () =>
    requestedDealId.value
      ? `crm:new_proposal:deal:${requestedDealId.value}`
      : 'crm:new_proposal',
  {
    active: showForm,
    snapshot: () => ({
      origin: origin.value,
      deal_id: dealId.value,
      company_id: companyId.value,
      contact_id: contactId.value,
      business_unit_id: businessUnitId.value,
      commercial: { ...proposalForm },
      discount: proposalDiscount.value,
      items: creationItems.value,
      pending_item: { ...itemForm },
    }),
    restore: draft => {
      origin.value = draft.origin || 'deal';
      dealId.value = draft.deal_id || '';
      companyId.value = draft.company_id || null;
      contactId.value = draft.contact_id || null;
      businessUnitId.value = draft.business_unit_id || null;
      Object.assign(proposalForm, draft.commercial || {});
      proposalDiscount.value = draft.discount || '';
      creationItems.value = draft.items || [];
      Object.assign(itemForm, draft.pending_item || {});
    },
    reset: () => {
      // The creation draft shares these fields with the detail editor. Preserve
      // the active detail until its own native draft key watcher has saved it.
      if (selectedProposal.value) return;
      origin.value = 'deal';
      dealId.value = '';
      companyId.value = null;
      contactId.value = null;
      businessUnitId.value = null;
      creationItems.value = [];
      proposalDiscount.value = '';
      Object.assign(proposalForm, initialProposalForm);
      Object.assign(itemForm, {
        product_id: '',
        quantity: 1,
        unit_price: '',
        discount: '',
        commercial_gratuity: {},
      });
    },
  }
);
const formSnapshot = () =>
  JSON.stringify([proposalForm, proposalDiscount.value]);
const hasUnsavedChanges = computed(
  () => Boolean(selectedProposal.value) && savedForm.value !== formSnapshot()
);
const proposalHasItems = computed(
  () =>
    Number(
      selectedProposal.value?.items_count ??
        selectedProposal.value?.items?.length ??
        0
    ) > 0
);
const deliveryBlocked = computed(
  () =>
    !proposalHasItems.value ||
    Boolean(sendingChannel.value || actionWorking.value) ||
    loadingDetails.value ||
    saving.value ||
    itemSaving.value ||
    hasUnsavedChanges.value ||
    hasPendingItem.value ||
    itemUpdateFailed.value ||
    ['accepted', 'canceled', 'rejected', 'expired'].includes(
      selectedProposal.value?.status
    )
);
const withoutMonthlyFee = computed({
  get: () => !proposalForm.has_monthly_fee,
  set: value => {
    proposalForm.has_monthly_fee = !value;
  },
});
const centsFromInput = moneyCents;
const moneyInput = centsInput;
const installmentPreview = computed(() => {
  const values = selectedProposal.value?.installment_plan_cents || [];
  if (!values.length) return '';
  const unique = [...new Set(values)];
  if (unique.length === 1)
    return `${values.length} x R$ ${moneyInput(unique[0]).replace('.', ',')}`;
  return values
    .map(value => `R$ ${moneyInput(value).replace('.', ',')}`)
    .join(' + ');
});
const proposalStats = computed(() => [
  {
    label: 'Propostas',
    value: proposals.value.length,
    detail: 'Total carregado',
    icon: 'i-lucide-files',
    tone: 'blue',
  },
  {
    label: 'Rascunhos',
    value: proposals.value.filter(proposal => proposal.status === 'draft')
      .length,
    detail: 'Em preparação',
    icon: 'i-lucide-file-pen-line',
    tone: 'amber',
  },
  {
    label: 'Enviadas',
    value: proposals.value.filter(proposal =>
      ['sent', 'viewed'].includes(proposal.status)
    ).length,
    detail: 'Aguardando retorno',
    icon: 'i-lucide-send',
    tone: 'iris',
  },
  {
    label: 'Aceitas',
    value: proposals.value.filter(proposal => proposal.status === 'accepted')
      .length,
    detail: 'Confirmadas pelo cliente',
    icon: 'i-lucide-badge-check',
    tone: 'teal',
  },
]);
const proposalProgress = computed(() => {
  const proposal = selectedProposal.value || {};
  const approvalComplete = Boolean(
    proposal.approval?.status === 'approved' ||
      proposal.approval?.status === 'not_required' ||
      ['sent', 'viewed', 'accepted'].includes(proposal.status)
  );
  const wasSent = Boolean(
    proposal.sent_at || ['sent', 'viewed', 'accepted'].includes(proposal.status)
  );
  const wasViewed = Boolean(
    proposal.viewed_at || ['viewed', 'accepted'].includes(proposal.status)
  );
  const wasAccepted = Boolean(
    proposal.accepted_at || proposal.status === 'accepted'
  );
  return [
    { label: 'Rascunho', complete: true, icon: 'i-lucide-file-pen-line' },
    {
      label: 'Aprovação interna',
      complete: approvalComplete,
      icon: 'i-lucide-shield-check',
    },
    { label: 'Enviada', complete: wasSent, icon: 'i-lucide-send' },
    { label: 'Visualizada', complete: wasViewed, icon: 'i-lucide-eye' },
    { label: 'Aceita', complete: wasAccepted, icon: 'i-lucide-badge-check' },
  ];
});

const { segmentParams, watchSegment } = useCustomerSegmentFilter();
const refresh = async () => {
  if (props.request) return;
  const authority = identity.value;
  listGeneration += 1;
  const generation = listGeneration;
  listIdentity.value = null;
  await store.dispatch('jrcCrm/proposals/fetchProposals', segmentParams());
  if (disposed || authority !== identity.value || generation !== listGeneration)
    return;
  listIdentity.value = authority;
};
watchSegment(refresh);
const billingLabel = value =>
  ({
    one_time: 'Cobrança única',
    monthly: 'Mensal',
    annual: 'Anual',
    usage: 'Por uso',
  })[value] ||
  value ||
  'Cobrança única';

const detailActive = ref(false);
const detailDraftId = ref(null);
const detailDraft = useFormDraft(
  () => 'crm:proposal_edit:' + detailDraftId.value,
  {
    active: detailActive,
    snapshot: () => ({
      proposal_id: selectedProposal.value?.id,
      commercial: { ...proposalForm },
      discount: proposalDiscount.value,
      pending_item: { ...itemForm },
    }),
    reset: () => {},
    restore: draft => {
      if (String(draft.proposal_id) === String(selectedProposal.value?.id)) {
        Object.assign(proposalForm, draft.commercial || {});
        proposalDiscount.value = draft.discount || '';
        Object.assign(itemForm, draft.pending_item || {});
      }
    },
  }
);
function resetWorking() {
  saving.value = false;
  loadingDetails.value = false;
  itemSaving.value = false;
  pdfLoading.value = false;
  actionWorking.value = '';
  sendingChannel.value = '';
}
function resetEditing() {
  Object.keys(proposalForm).forEach(key => delete proposalForm[key]);
  Object.assign(proposalForm, initialProposalForm);
  Object.assign(itemForm, {
    product_id: '',
    quantity: 1,
    unit_price: '',
    discount: '',
    commercial_gratuity: {},
  });
  savedForm.value = '';
  proposalDiscount.value = '';
  itemUpdateFailed.value = false;
}

function closeProposal(notify = true) {
  closePdfPreview();
  reviewingDelivery.value = false;
  if (selectedProposal.value && hasUnsavedChanges.value) detailDraft.flush();
  const dialog = proposalDialog.value;
  detailActive.value = false;
  viewGeneration += 1;
  resetWorking();
  selectedProposal.value = null;
  resetEditing();
  dialog?.close();
  if (notify && props.request) emit('close');
}

const loadProducts = async () => {
  const context = captureContext();
  if (products.value.length) return;
  const { data } = await productsAPI.list({ active: true });
  if (!currentContext(context)) return;
  products.value = data;
};

const openForm = async () => {
  if (openingCreation.value || showForm.value) return;
  if (selectedProposal.value) closeProposal(false);
  viewGeneration += 1;
  const context = captureContext();
  const pinnedDeal = requestedDealId.value;
  openingCreation.value = true;
  let loadError = 'CRM.DEAL_CREATION.LOAD_ERROR';
  try {
    const { data } = pinnedDeal
      ? await dealsAPI.show(pinnedDeal)
      : await dealsAPI.list({ status: 'open' });
    if (!currentContext(context)) return;
    const selectedContactId = props.request
      ? String(props.request.contactId ?? '')
      : route.query.contactId;
    let eligible = pinnedDeal ? [data] : data;
    if (
      !pinnedDeal &&
      typeof selectedContactId === 'string' &&
      /^\d+$/.test(selectedContactId)
    ) {
      eligible = data.filter(
        deal =>
          String(deal.contact_id) === selectedContactId ||
          deal.contacts?.some(
            contact => String(contact.id) === selectedContactId
          )
      );
    }
    deals.value = eligible;
    const restored = creationDraft.open();
    if (restored) useAlert(t('CRM.CREATION.RECOVERED'));
    if (pinnedDeal) {
      origin.value = 'deal';
      dealId.value = deals.value[0]?.id || '';
    } else if (!restored) {
      dealId.value = deals.value.length === 1 ? deals.value[0].id : '';
      if (
        props.request?.contactId &&
        hasCustomerMaster.value &&
        !dealId.value
      ) {
        origin.value = 'customer';
        contactId.value = props.request.contactId;
      }
    }
    loadError = 'CRM.PROPOSAL_LAYOUT.OPTIONS_LOAD_ERROR';
    if (proposalsAPI.creationOptions) {
      const options = await proposalsAPI.creationOptions();
      if (!currentContext(context)) return;
      operatingUnits.value = options.data.business_units || [];
      if (!businessUnitId.value && operatingUnits.value.length === 1)
        businessUnitId.value = operatingUnits.value[0].id;
    }
    await loadProducts();
    if (!currentContext(context)) return;
    creationSection.value = pinnedDeal ? 'items' : 'client';
    showForm.value = true;
  } catch {
    if (currentContext(context)) {
      useAlert(t(loadError));
      if (props.request) emit('close');
    }
  } finally {
    if (currentContext(context)) openingCreation.value = false;
  }
};

const hydrateProposalForm = data => {
  proposalForm.title = data.title || '';
  proposalForm.solution_description = data.solution_description || '';
  proposalForm.implementation = moneyInput(data.implementation_cents);
  proposalForm.monthly = moneyInput(data.monthly_cents);
  proposalForm.has_monthly_fee = data.has_monthly_fee ?? true;
  proposalForm.shipping = moneyInput(data.shipping_cents);
  proposalForm.shipping_mode = data.shipping_mode || 'not_applicable';
  proposalForm.shipping_in_installments = data.shipping_in_installments ?? true;
  proposalForm.owner_id = data.owner?.id || '';
  proposalForm.payment_condition = data.payment_condition || 'cash';
  proposalForm.down_payment = moneyInput(data.down_payment_cents);
  proposalForm.installments_count = data.installments_count || 1;
  proposalForm.valid_until = data.valid_until || '';
  proposalForm.term_months = data.term_months || 12;
  proposalForm.commercial_notes = data.commercial_notes || '';
  proposalForm.next_steps = data.next_steps || '';
  proposalForm.issuer_company_name = data.issuer?.company_name || 'Grupo JRC';
  proposalForm.issuer_tax_id = data.issuer?.tax_id || '';
  proposalForm.issuer_unit = data.issuer?.unit || '';
  proposalForm.payment_method = data.payment?.method || '';
  proposalForm.billing_day = data.payment?.billing_day || '';
  proposalForm.first_billing_days = data.payment?.first_billing_days || 0;
  proposalForm.taxes_included = data.payment?.taxes_included ?? true;
  proposalForm.annual_adjustment_index =
    data.payment?.annual_adjustment_index || 'IPCA';
  proposalForm.renewal_type = data.payment?.renewal_type || 'automatic';
  proposalForm.cancellation_penalty_percent =
    data.payment?.cancellation_penalty_percent || 0;
  proposalForm.follow_up_enabled = data.follow_up?.enabled ?? true;
  proposalForm.follow_up_days = data.follow_up?.days ?? 3;
  proposalDiscount.value = moneyInput(data.discount_cents);
  savedForm.value = formSnapshot();
};

const openProposal = async (proposal, { edit = false } = {}) => {
  editingProposal.value = edit;
  editSection.value = 'client';
  closePdfPreview();
  reviewingDelivery.value = false;
  detailDraft.flush();
  detailActive.value = false;
  viewGeneration += 1;
  resetWorking();
  resetEditing();
  const context = captureContext();
  detailDraftId.value = proposal.id;
  itemUpdateFailed.value = false;
  loadingDetails.value = true;
  selectedProposal.value = proposal;
  try {
    const [{ data }] = await Promise.all([
      proposalsAPI.show(proposal.id),
      loadProducts(),
    ]);
    if (!currentContext(context)) return false;
    if (String(data.id) !== String(proposal.id))
      throw new Error('Proposal detail identity mismatch');
    selectedProposal.value = data;
    if (data.locked) editingProposal.value = false;
    hydrateProposalForm(data);
    if (!data.locked) {
      detailDraft.open();
      detailActive.value = true;
    }
    return true;
  } catch {
    if (!currentContext(context)) return false;
    closeProposal();
    useAlert('Não foi possível abrir a proposta.');
    return false;
  } finally {
    if (currentContext(context)) loadingDetails.value = false;
  }
};

const returnToDeal = () => {
  if (saving.value || !requestedDealId.value) return;
  creationDraft.flush();
  router.push({
    name: 'crm_deals',
    params: { accountId: route.params.accountId },
    query: { dealId: requestedDealId.value },
  });
};
const createProposal = async event => {
  if (!canCreateProposal.value || saving.value) return;
  if (hasPendingItem.value) {
    goToCreationSection('items');
    useAlert(t('CRM.PROPOSAL_LAYOUT.PENDING_ITEM'));
    return;
  }
  const reviewDelivery = event?.submitter?.value === 'review-delivery';
  if (requestedDealId.value && String(dealId.value) !== requestedDealId.value)
    return;
  const context = captureContext();
  const savingDraftKey = creationDraft.key.value;
  saving.value = true;
  try {
    const dealOverrides = {
      ...(proposalForm.title ? { title: proposalForm.title } : {}),
      ...(proposalForm.valid_until
        ? { valid_until: proposalForm.valid_until }
        : {}),
    };
    const payload =
      origin.value === 'deal'
        ? {
            deal_id: dealId.value,
            business_unit_id: businessUnitId.value,
            ...(creationItems.value.length
              ? { items: creationItems.value }
              : {}),
            ...(Object.keys(dealOverrides).length
              ? { proposal: dealOverrides }
              : {}),
          }
        : {
            company_id: companyId.value,
            contact_id: contactId.value,
            business_unit_id: businessUnitId.value,
            proposal: {
              title: proposalForm.title || undefined,
              solution_description: proposalForm.solution_description,
              commercial_notes: proposalForm.commercial_notes,
              notes: proposalForm.notes,
              payment_method: proposalForm.payment_method,
              payment_condition: proposalForm.payment_condition,
              installments_count: Number(proposalForm.installments_count || 1),
              down_payment_cents: centsFromInput(proposalForm.down_payment),
              discount_cents: centsFromInput(proposalDiscount.value),
              valid_until: proposalForm.valid_until || undefined,
              term_months: Number(proposalForm.term_months || 12),
              next_steps: proposalForm.next_steps,
              has_monthly_fee: proposalForm.has_monthly_fee,
              monthly_cents: centsFromInput(proposalForm.monthly),
              shipping_cents: centsFromInput(proposalForm.shipping),
              shipping_mode: proposalForm.shipping_mode,
              shipping_in_installments: proposalForm.shipping_in_installments,
              issuer_company_name: proposalForm.issuer_company_name,
              issuer_tax_id: proposalForm.issuer_tax_id || null,
              issuer_unit: proposalForm.issuer_unit || null,
              billing_day: proposalForm.billing_day
                ? Number(proposalForm.billing_day)
                : null,
              first_billing_days: Number(proposalForm.first_billing_days || 0),
              taxes_included: proposalForm.taxes_included,
              annual_adjustment_index: proposalForm.annual_adjustment_index,
              renewal_type: proposalForm.renewal_type,
              cancellation_penalty_percent: Number(
                proposalForm.cancellation_penalty_percent || 0
              ),
              follow_up_enabled: proposalForm.follow_up_enabled,
              follow_up_days: Number(proposalForm.follow_up_days || 0),
            },
            items: creationItems.value,
          };
    const { data } = await proposalsAPI.create(payload);
    if (!currentContext(context) || !creationDraft.complete(savingDraftKey))
      return;
    creationDialog.value?.close();
    showForm.value = false;
    dealId.value = '';
    emit('saved');
    await refresh();
    if (!currentContext(context)) return;
    if (!(await openProposal(data))) return;
    if (reviewDelivery) await openDeliveryReview();
    useAlert(
      origin.value === 'deal'
        ? 'Proposta criada com os dados do negócio.'
        : 'Proposta criada para o cliente do Cadastro Mestre.'
    );
  } catch (requestError) {
    if (!currentContext(context)) return;
    useAlert(
      requestError.response?.data?.errors?.join(', ') ||
        'Não foi possível criar a proposta.'
    );
  } finally {
    if (currentContext(context)) saving.value = false;
  }
};

const addCreationItem = () => {
  if (!itemForm.product_id || saving.value) return;
  const quantity = Number(itemForm.quantity);
  let unitPrice;
  let discount;
  try {
    unitPrice = centsFromInput(itemForm.unit_price);
    discount = centsFromInput(itemForm.discount);
  } catch {
    useAlert(t('CRM.SALES_FLOW.INVALID_PRODUCT'));
    return;
  }
  if (
    !Number.isFinite(quantity) ||
    quantity <= 0 ||
    discount > unitPrice * quantity
  ) {
    useAlert(t('CRM.SALES_FLOW.INVALID_PRODUCT'));
    return;
  }
  creationItems.value.push({
    product_id: itemForm.product_id,
    quantity,
    unit_price_cents: unitPrice,
    discount_cents: discount,
  });
  Object.assign(itemForm, {
    product_id: '',
    quantity: 1,
    unit_price: '',
    discount: '',
    commercial_gratuity: {},
  });
};
const deleteProposal = async proposal => {
  const context = captureContext();
  if (!window.confirm(t('CRM.CREATION.DELETE_CONFIRM'))) return;
  try {
    await proposalsAPI.delete(proposal.id);
    if (!currentContext(context)) return;
    if (selectedProposal.value?.id === proposal.id) closeProposal();
    await refresh();
    useAlert(t('CRM.CREATION.DELETED'));
  } catch (requestError) {
    if (!currentContext(context)) return;
    useAlert(
      requestError.response?.data?.errors?.join(', ') ||
        t('CRM.CREATION.DELETE_ERROR')
    );
  }
};

const applyProposalResponse = async (data, preserveDraft, context) => {
  if (
    !currentContext(context) ||
    String(data.id) !== String(selectedProposal.value?.id)
  )
    return false;
  const dirty = preserveDraft && hasUnsavedChanges.value;
  selectedProposal.value = data;
  if (!dirty) hydrateProposalForm(data);
  await refresh();
  return currentContext(context);
};

const persistCommercialData = async (showSuccess = true) => {
  const context = captureContext();
  if (
    !selectedProposal.value ||
    selectedProposal.value.locked ||
    loadingDetails.value ||
    saving.value
  )
    return false;
  saving.value = true;
  try {
    const { data } = await proposalsAPI.update(selectedProposal.value.id, {
      proposal: {
        title: proposalForm.title,
        solution_description: proposalForm.solution_description,
        implementation_cents: centsFromInput(proposalForm.implementation),
        monthly_cents: proposalForm.has_monthly_fee
          ? centsFromInput(proposalForm.monthly)
          : 0,
        has_monthly_fee: proposalForm.has_monthly_fee,
        shipping_cents: centsFromInput(proposalForm.shipping),
        shipping_mode: proposalForm.shipping_mode,
        shipping_in_installments: proposalForm.shipping_in_installments,
        owner_id: proposalForm.owner_id || undefined,
        payment_condition: proposalForm.payment_condition,
        down_payment_cents: centsFromInput(proposalForm.down_payment),
        installments_count: Number(proposalForm.installments_count || 1),
        valid_until: proposalForm.valid_until || null,
        term_months: Number(proposalForm.term_months || 12),
        commercial_notes: proposalForm.commercial_notes,
        next_steps: proposalForm.next_steps,
        discount_cents: centsFromInput(proposalDiscount.value),
        issuer_company_name: proposalForm.issuer_company_name,
        issuer_tax_id: proposalForm.issuer_tax_id || null,
        issuer_unit: proposalForm.issuer_unit || null,
        payment_method: proposalForm.payment_method || null,
        billing_day: proposalForm.billing_day
          ? Number(proposalForm.billing_day)
          : null,
        first_billing_days: Number(proposalForm.first_billing_days || 0),
        taxes_included: proposalForm.taxes_included,
        annual_adjustment_index: proposalForm.annual_adjustment_index || 'IPCA',
        renewal_type: proposalForm.renewal_type,
        cancellation_penalty_percent: Number(
          proposalForm.cancellation_penalty_percent || 0
        ),
        follow_up_enabled: proposalForm.follow_up_enabled,
        follow_up_days: Number(proposalForm.follow_up_days || 0),
      },
    });
    if (!(await applyProposalResponse(data, false, context))) return false;
    detailDraft.complete();
    if (showSuccess) useAlert('Dados comerciais da proposta atualizados.');
    return true;
  } catch (requestError) {
    if (!currentContext(context)) return false;
    useAlert(
      requestError.response?.data?.errors?.join(', ') ||
        'Não foi possível salvar a proposta.'
    );
    return false;
  } finally {
    if (currentContext(context)) saving.value = false;
  }
};

const saveCommercialData = () => persistCommercialData(true);
const saveEditedProposal = async review => {
  if (!proposalForm.title.trim()) {
    goToEditSection('client');
    await nextTick();
    detailBody.value?.querySelector('form')?.reportValidity();
    return;
  }
  if (hasPendingItem.value || itemUpdateFailed.value) {
    goToEditSection('items');
    useAlert(
      t(
        hasPendingItem.value
          ? 'CRM.PROPOSAL_LAYOUT.PENDING_ITEM'
          : 'CRM.PROPOSAL_PDF.UNSAVED'
      )
    );
    return;
  }
  if (!(await saveCommercialData())) return;
  if (review) goToEditSection('delivery');
};

const selectProduct = () => {
  const product = products.value.find(
    item => String(item.id) === String(itemForm.product_id)
  );
  itemForm.unit_price = product ? moneyInput(product.unit_price_cents) : '';
};

const addItem = async () => {
  const context = captureContext();
  if (!selectedProposal.value || loadingDetails.value || itemSaving.value)
    return;
  itemSaving.value = true;
  try {
    const { data } = await proposalsAPI.createItem(selectedProposal.value.id, {
      item: {
        product_id: itemForm.product_id,
        quantity: Number(itemForm.quantity || 1),
        unit_price_cents: centsFromInput(itemForm.unit_price),
        commercial_gratuity: itemForm.commercial_gratuity,
      },
    });
    if (!(await applyProposalResponse(data, true, context))) return;
    itemForm.product_id = '';
    itemForm.quantity = 1;
    itemForm.unit_price = '';
    itemForm.commercial_gratuity = {};
  } catch (requestError) {
    if (!currentContext(context)) return;
    useAlert(
      requestError.response?.data?.errors?.join(', ') ||
        'Não foi possível adicionar o produto.'
    );
  } finally {
    if (currentContext(context)) itemSaving.value = false;
  }
};

const updateItem = async item => {
  const context = captureContext();
  if (
    !selectedProposal.value?.items?.some(row => row.id === item.id) ||
    loadingDetails.value ||
    itemSaving.value
  )
    return;
  itemSaving.value = true;
  try {
    const { data } = await proposalsAPI.updateItem(
      selectedProposal.value.id,
      item.id,
      {
        item: {
          quantity: Number(item.quantity || 1),
          unit_price_cents: Number(item.unit_price_cents || 0),
          discount_cents: Number(item.discount_cents || 0),
          commercial_gratuity: item.commercial_gratuity || {},
        },
      }
    );
    await applyProposalResponse(data, true, context);
  } catch {
    if (!currentContext(context)) return;
    itemUpdateFailed.value = true;
    useAlert('Não foi possível atualizar o item.');
  } finally {
    if (currentContext(context)) itemSaving.value = false;
  }
};

const updateItemPrice = (item, value) => {
  item.unit_price_cents = centsFromInput(value);
  updateItem(item);
};

const updateItemDiscount = (item, value) => {
  item.discount_cents = centsFromInput(value);
  updateItem(item);
};

const removeItem = async item => {
  const context = captureContext();
  if (
    !selectedProposal.value?.items?.some(row => row.id === item.id) ||
    loadingDetails.value ||
    itemSaving.value
  )
    return;
  itemSaving.value = true;
  try {
    const { data } = await proposalsAPI.deleteItem(
      selectedProposal.value.id,
      item.id
    );
    await applyProposalResponse(data, true, context);
  } catch {
    if (!currentContext(context)) return;
    useAlert('Não foi possível remover o item.');
  } finally {
    if (currentContext(context)) itemSaving.value = false;
  }
};

const publicProposalUrl = proposal =>
  proposal?.public_url ||
  (proposal?.public_path
    ? `${window.location.origin}${proposal.public_path}`
    : '');

const downloadPdf = async (
  proposal = selectedProposal.value,
  preview = false
) => {
  const context = captureContext();
  if (
    !proposal ||
    pdfLoading.value ||
    loadingDetails.value ||
    saving.value ||
    itemSaving.value
  )
    return;
  if (
    proposal.id === selectedProposal.value?.id &&
    (hasUnsavedChanges.value || hasPendingItem.value || itemUpdateFailed.value)
  ) {
    useAlert(t('CRM.PROPOSAL_PDF.UNSAVED'));
    return;
  }
  pdfLoading.value = true;
  try {
    const { data } = await proposalsAPI.pdf(proposal.id);
    if (!currentContext(context)) return;
    const url = URL.createObjectURL(data);
    if (preview) {
      closePdfPreview();
      pdfPreviewUrl.value = url;
      await openDeliveryReview();
      return;
    }
    const link = document.createElement('a');
    link.href = url;
    link.download = `proposta-${proposal.id}-v${proposal.version_number || 1}.pdf`;
    document.body.appendChild(link);
    try {
      link.click();
    } finally {
      link.remove();
      // Chromium needs the blob to remain alive while the download starts.
      setTimeout(() => URL.revokeObjectURL(url), 60000);
    }
  } catch {
    if (!currentContext(context)) return;
    useAlert(t('CRM.PROPOSAL_PDF.ERROR'));
  } finally {
    if (currentContext(context)) pdfLoading.value = false;
  }
};

const previewProposal = () => {
  if (loadingDetails.value) return;
  if (!selectedProposal.value?.sent_at) {
    downloadPdf(selectedProposal.value, true);
    return;
  }
  const url = publicProposalUrl(selectedProposal.value);
  if (url)
    window.open(
      `${url}${url.includes('?') ? '&' : '?'}preview=1`,
      '_blank',
      'noopener'
    );
};

const copyPublicLink = async () => {
  const context = captureContext();
  if (loadingDetails.value) return;
  const url = publicProposalUrl(selectedProposal.value);
  if (!url) {
    useAlert('Não foi possível gerar o link público da proposta.');
    return;
  }

  try {
    await navigator.clipboard.writeText(url);
    if (!currentContext(context)) return;
    useAlert('Link público copiado.');
  } catch {
    if (!currentContext(context)) return;
    const input = document.createElement('textarea');
    input.value = url;
    document.body.appendChild(input);
    input.select();
    document.execCommand('copy');
    input.remove();
    useAlert('Link público copiado.');
  }
};

const duplicateProposal = async () => {
  const context = captureContext();
  if (
    !selectedProposal.value ||
    loadingDetails.value ||
    saving.value ||
    itemSaving.value ||
    actionWorking.value
  )
    return;
  actionWorking.value = 'duplicate';
  try {
    const { data } = await proposalsAPI.duplicate(selectedProposal.value.id);
    if (!currentContext(context)) return;
    await refresh();
    if (!currentContext(context)) return;
    if (!(await openProposal(data))) return;
    useAlert('Nova versão criada como rascunho.');
  } catch (requestError) {
    if (!currentContext(context)) return;
    useAlert(
      requestError.response?.data?.errors?.join(', ') ||
        'Não foi possível duplicar a proposta.'
    );
  } finally {
    if (currentContext(context)) actionWorking.value = '';
  }
};

const requestApproval = async () => {
  const context = captureContext();
  if (
    !selectedProposal.value ||
    loadingDetails.value ||
    saving.value ||
    itemSaving.value ||
    actionWorking.value
  )
    return;
  actionWorking.value = 'approval';
  try {
    const saved = selectedProposal.value.locked
      ? true
      : await persistCommercialData(false);
    if (!saved || !currentContext(context)) return;
    const { data } = await proposalsAPI.requestApproval(
      selectedProposal.value.id
    );
    if (!(await applyProposalResponse(data, true, context))) return;
    useAlert('Proposta encaminhada para aprovação interna.');
  } catch (requestError) {
    if (!currentContext(context)) return;
    useAlert(
      requestError.response?.data?.errors?.join(', ') ||
        'Não foi possível solicitar aprovação.'
    );
  } finally {
    if (currentContext(context)) actionWorking.value = '';
  }
};

const updateApproval = async (approvalType, decision = 'approved') => {
  const context = captureContext();
  if (
    !selectedProposal.value ||
    loadingDetails.value ||
    saving.value ||
    itemSaving.value ||
    actionWorking.value
  )
    return;
  actionWorking.value = approvalType;
  try {
    const { data } = await proposalsAPI.approve(
      selectedProposal.value.id,
      approvalType,
      decision
    );
    if (!(await applyProposalResponse(data, true, context))) return;
    useAlert(
      decision === 'approved'
        ? 'Aprovação registrada.'
        : 'Reprovação registrada.'
    );
  } catch (requestError) {
    if (!currentContext(context)) return;
    useAlert(
      requestError.response?.data?.errors?.join(', ') ||
        'Não foi possível atualizar a aprovação.'
    );
  } finally {
    if (currentContext(context)) actionWorking.value = '';
  }
};

const directDeliveryAttempts = new Map();
const sendProposal = async channel => {
  const context = captureContext();
  if (
    !selectedProposal.value ||
    loadingDetails.value ||
    itemSaving.value ||
    sendingChannel.value
  )
    return;
  sendingChannel.value = channel;
  try {
    if (hasUnsavedChanges.value && !(await persistCommercialData(false)))
      return;
    if (!currentContext(context)) return;
    const proposalId = selectedProposal.value.id;
    const attempt = JSON.stringify([
      identity.value,
      proposalId,
      channel,
      selectedProposal.value.updated_at,
    ]);
    if (!directDeliveryAttempts.has(attempt))
      directDeliveryAttempts.set(attempt, crypto.randomUUID());
    const { data } = await proposalsAPI.sendProposal(
      proposalId,
      channel,
      directDeliveryAttempts.get(attempt)
    );
    directDeliveryAttempts.delete(attempt);
    if (!(await applyProposalResponse(data.proposal, true, context))) return;
    useAlert(
      `Proposta enviada por ${channel === 'email' ? 'e-mail' : 'WhatsApp'} e registrada na conversa.`
    );
  } catch (requestError) {
    if (!currentContext(context)) return;
    useAlert(
      requestError.response?.data?.errors?.join(', ') ||
        'Não foi possível enviar a proposta pela conversa existente.'
    );
  } finally {
    if (currentContext(context)) sendingChannel.value = '';
  }
};

const recipientDeliverySubmitted = async data => {
  const context = captureContext();
  if (data.proposal?.id !== selectedProposal.value?.id) return;
  await applyProposalResponse(data.proposal, true, context);
};

const convertProposalToOrder = async () => {
  const context = captureContext();
  if (
    !selectedProposal.value ||
    loadingDetails.value ||
    saving.value ||
    itemSaving.value ||
    actionWorking.value
  )
    return;
  if (selectedProposal.value.status !== 'accepted') {
    useAlert('Somente propostas aceitas podem ser convertidas em pedido.');
    return;
  }
  actionWorking.value = 'order';
  try {
    const { data } = await proposalsAPI.convertToOrder(
      selectedProposal.value.id
    );
    if (!currentContext(context)) return;
    useAlert(`Pedido ${data.order_number || data.id} criado com sucesso.`);
    router.push({
      name: 'crm_orders',
      params: { accountId: route.params.accountId },
      query: { orderId: data.id },
    });
  } catch (requestError) {
    if (!currentContext(context)) return;
    useAlert(
      requestError.response?.data?.errors?.join(', ') ||
        'Não foi possível converter a proposta em pedido.'
    );
  } finally {
    if (currentContext(context)) actionWorking.value = null;
  }
};

const sendFromRow = async (proposal, channel) => {
  if (await openProposal(proposal)) await sendProposal(channel);
};
const previewFromRow = async proposal => {
  if (await openProposal(proposal)) previewProposal();
};
const closeCreationForm = () => {
  if (saving.value || showContactForm.value) return;
  viewGeneration += 1;
  const dialog = creationDialog.value;
  showForm.value = false;
  resetWorking();
  dialog?.close();
  if (props.request) emit('close');
};

onMounted(async () => {
  const context = captureContext();
  await Promise.all([refresh(), store.dispatch('agents/get')]);
  if (!currentContext(context)) return;
  if (props.request) {
    if (props.request.proposalId)
      await openProposal({ id: props.request.proposalId });
    else await openForm();
    return;
  }
  const { proposalId } = route.query;
  if (typeof proposalId === 'string' && /^\d+$/.test(proposalId)) {
    await openProposal({ id: proposalId });
  } else if (route.query.new === '1') {
    await openForm();
  }
});
const clearAuthorityView = () => {
  closeProposal(false);
  creationDialog.value?.close();
  showForm.value = false;
  showContactForm.value = false;
  openingCreation.value = false;
  directDeliveryAttempts.clear();
  detailDraftId.value = null;
  creationItems.value = [];
  deals.value = [];
  products.value = [];
  operatingUnits.value = [];
  origin.value = 'deal';
  dealId.value = '';
  companyId.value = null;
  contactId.value = null;
  businessUnitId.value = null;
  listIdentity.value = null;
};
watch(
  identity,
  () => {
    clearAuthorityView();
    if (props.request) emit('close');
    return refresh();
  },
  { flush: 'sync' }
);
onBeforeUnmount(() => {
  closePdfPreview();
  disposed = true;
  listGeneration += 1;
  clearAuthorityView();
});
</script>

<template>
  <div
    :class="
      request
        ? 'contents'
        : 'relative flex h-full flex-col gap-5 overflow-auto bg-n-surface-1 p-4 sm:p-6'
    "
  >
    <CrmPageHeader
      v-if="!request"
      eyebrow="Documentos comerciais"
      title="Propostas"
      description="Crie, acompanhe e envie propostas vinculadas aos negócios."
      icon="i-lucide-file-signature"
      tone="teal"
    >
      <template #actions>
        <button
          type="button"
          class="rounded-xl bg-n-brand px-4 py-2.5 text-sm font-semibold text-white shadow-md"
          :disabled="openingCreation"
          @click="openForm"
        >
          <i class="i-lucide-plus mr-1 size-4" /> Nova proposta
        </button>
      </template>
    </CrmPageHeader>

    <div v-if="!request" class="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
      <CrmStatCard
        v-for="item in proposalStats"
        :key="item.label"
        :label="item.label"
        :value="item.value"
        :detail="item.detail"
        :icon="item.icon"
        :tone="item.tone"
      />
    </div>

    <div
      v-if="!request"
      class="min-h-[360px] flex-1 overflow-auto rounded-2xl border border-n-weak bg-n-solid-2 shadow-sm"
    >
      <table class="min-w-full divide-y divide-n-weak text-sm">
        <thead
          class="sticky top-0 z-10 bg-n-alpha-2 text-left text-xs font-semibold uppercase text-n-slate-10"
        >
          <tr>
            <th class="px-5 py-3">Título</th>
            <th class="px-5 py-3">{{ t('CRM.CREATION.ORIGIN') }}</th>
            <th class="px-5 py-3">Status</th>
            <th class="px-5 py-3">Itens</th>
            <th class="px-5 py-3">Total</th>
            <th class="px-5 py-3">Criada em</th>
            <th class="px-5 py-3 text-right">Ações</th>
          </tr>
        </thead>
        <tbody class="divide-y divide-n-weak">
          <tr v-if="loading">
            <td colspan="7" class="px-6 py-12 text-center text-n-slate-10">
              Carregando propostas…
            </td>
          </tr>
          <tr v-else-if="error">
            <td colspan="7" class="px-6 py-12 text-center text-n-ruby-11">
              {{ error }}
            </td>
          </tr>
          <tr v-else-if="!proposals.length">
            <td colspan="7" class="px-6 py-12 text-center text-n-slate-10">
              Nenhuma proposta encontrada.
            </td>
          </tr>
          <tr
            v-for="proposal in proposals"
            :key="proposal.id"
            class="hover:bg-n-alpha-2"
          >
            <td
              class="cursor-pointer px-5 py-4 font-medium"
              @click="openProposal(proposal)"
            >
              <p>{{ proposal.title }}</p>
              <p class="mt-1 text-xs font-normal text-n-slate-10">
                {{ proposal.proposal_number || `PROP-${proposal.id}` }} · versão
                {{ proposal.version_number || 1 }}
              </p>
            </td>
            <td class="px-5 py-4 text-n-slate-11">
              {{
                proposal.deal?.title ||
                proposal.company?.name ||
                proposal.customer?.name ||
                'Cliente sem negócio'
              }}
            </td>
            <td class="px-5 py-4">
              <CrmStatusBadge :value="proposal.status" />
              <p
                v-if="
                  proposal.status === 'draft' &&
                  proposal.approval?.status === 'approved'
                "
                class="mt-1 text-xs font-medium text-n-teal-11"
              >
                {{ $t('CRM.PROPOSALS.APPROVED_READY') }}
              </p>
            </td>
            <td class="px-5 py-4 text-n-slate-11">
              {{ proposal.items_count || 0 }}
            </td>
            <td class="px-5 py-4">
              <CrmValueDisplay :cents="proposal.total_cents" />
            </td>
            <td class="px-5 py-4 text-n-slate-10">
              {{
                proposal.created_at_display ||
                formatCrmDate(proposal.created_at)
              }}
            </td>
            <td class="px-5 py-4">
              <div class="flex justify-end gap-1">
                <button
                  v-if="proposal.deletable"
                  type="button"
                  class="rounded-lg border border-n-weak p-2 text-n-ruby-11"
                  :title="t('CRM.CREATION.DELETE')"
                  @click="deleteProposal(proposal)"
                >
                  <i class="i-lucide-trash-2 size-4" />
                </button>
                <button
                  v-if="!proposal.locked"
                  type="button"
                  class="rounded-lg border border-n-weak p-2"
                  title="Editar"
                  @click="openProposal(proposal, { edit: true })"
                >
                  <i class="i-lucide-pencil size-4" />
                </button>
                <button
                  type="button"
                  class="rounded-lg border border-n-weak p-2"
                  title="Visualizar proposta"
                  @click="previewFromRow(proposal)"
                >
                  <i class="i-lucide-eye size-4" />
                </button>
                <button
                  type="button"
                  class="rounded-lg border border-n-weak p-2"
                  :title="t('CRM.PROPOSAL_PDF.DOWNLOAD')"
                  :disabled="pdfLoading"
                  @click="downloadPdf(proposal)"
                >
                  <i class="i-lucide-file-text size-4" />
                </button>
                <button
                  type="button"
                  class="rounded-lg border border-[#25D366]/40 p-2 text-[#168f48]"
                  title="Enviar por WhatsApp"
                  @click="sendFromRow(proposal, 'whatsapp')"
                >
                  <i class="i-lucide-message-circle size-4" />
                </button>
                <button
                  type="button"
                  class="rounded-lg border border-n-blue-6 p-2 text-n-blue-11"
                  title="Enviar por e-mail"
                  @click="sendFromRow(proposal, 'email')"
                >
                  <i class="i-lucide-mail size-4" />
                </button>
              </div>
            </td>
          </tr>
        </tbody>
      </table>
    </div>

    <Teleport to="body">
      <dialog
        v-if="showForm"
        ref="creationDialog"
        :class="crmControlClasses"
        class="fixed inset-0 m-auto w-[calc(100%-1.5rem)] max-w-6xl overflow-visible rounded-2xl border border-n-blue-5 bg-n-solid-2 p-0 shadow-2xl backdrop:bg-slate-950/55 sm:w-[calc(100%-3rem)]"
        aria-labelledby="new-proposal-title"
        @click.self="closeCreationForm"
        @cancel.self.prevent="closeCreationForm"
      >
        <form
          class="flex h-[min(42rem,calc(100dvh_-_3rem))] w-full flex-col overflow-hidden rounded-2xl"
          @invalid.capture="goToCreationSection('client')"
          @submit.prevent="createProposal"
        >
          <header
            class="flex shrink-0 flex-wrap items-center justify-between gap-3 border-b border-n-blue-5 bg-gradient-to-r from-n-blue-4 to-n-solid-2 p-4 sm:px-6"
          >
            <div class="flex min-w-0 items-center gap-3">
              <span
                class="grid size-10 shrink-0 place-items-center rounded-xl bg-n-blue-5 text-n-blue-11"
                aria-hidden="true"
              >
                <i class="i-lucide-file-text size-5" />
              </span>
              <div>
                <div class="flex flex-wrap items-center gap-2">
                  <h3
                    id="new-proposal-title"
                    class="text-lg font-bold text-n-slate-12"
                  >
                    {{ t('CRM.PROPOSAL_LAYOUT.TITLE') }}
                  </h3>
                  <span
                    class="rounded-full bg-n-solid-2 px-2 py-0.5 text-xs font-semibold text-n-blue-11"
                    >{{ t('CRM.PROPOSAL_LAYOUT.DRAFT') }}</span
                  >
                </div>
                <p class="text-sm text-n-slate-11">
                  {{ t('CRM.PROPOSAL_LAYOUT.DESCRIPTION') }}
                </p>
              </div>
            </div>
            <button
              type="button"
              class="rounded-lg p-2 text-n-slate-11 hover:bg-n-alpha-2"
              :aria-label="t('CRM.CREATION.CLOSE')"
              :disabled="saving"
              @click="closeCreationForm"
            >
              <i class="i-lucide-x size-5" aria-hidden="true" />
            </button>
          </header>
          <ProposalFlowTabs
            :section="creationSection"
            :label="t('CRM.PROPOSAL_LAYOUT.TITLE')"
            @select="goToCreationSection"
          />
          <div
            ref="creationBody"
            class="min-h-0 flex-1 overflow-y-auto p-4 sm:px-6"
          >
            <section
              v-show="creationSection === 'client'"
              id="new-proposal-client"
              class="space-y-3 rounded-xl border border-n-weak bg-n-solid-2 p-4"
            >
              <div class="flex flex-wrap items-center justify-between gap-2">
                <h4 class="font-bold">{{ t('CRM.PROPOSAL_LAYOUT.CLIENT') }}</h4>
                <button
                  v-if="requestedDealId && !request"
                  type="button"
                  :disabled="saving"
                  class="inline-flex items-center gap-2 text-sm font-semibold text-n-blue-11 hover:underline"
                  @click="returnToDeal"
                >
                  <i class="i-lucide-arrow-left size-4" aria-hidden="true" />{{
                    t('CRM.SALES_FLOW.RESTORE_DEAL')
                  }}
                </button>
              </div>
              <p
                v-if="requestedDealId && !dealId"
                role="alert"
                class="rounded-lg bg-n-amber-3 p-3 text-sm text-n-amber-11"
              >
                {{ t('CRM.SALES_FLOW.NO_SELECTED_DEAL') }}
              </p>
              <fieldset
                v-if="!requestedDealId"
                class="flex flex-wrap gap-4 text-sm"
              >
                <legend class="mb-2 font-semibold">
                  {{ t('CRM.CREATION.ORIGIN') }}
                </legend>
                <label class="inline-flex items-center gap-2"
                  ><input v-model="origin" type="radio" value="deal" />
                  {{ t('CRM.CREATION.FROM_DEAL') }}</label
                >
                <label
                  v-if="hasCustomerMaster"
                  class="inline-flex items-center gap-2"
                  ><input v-model="origin" type="radio" value="customer" />
                  {{ t('CRM.CREATION.FROM_CUSTOMER') }}</label
                >
              </fieldset>
              <div class="grid gap-3 sm:grid-cols-2">
                <label
                  v-if="origin === 'deal'"
                  class="block text-sm font-medium"
                >
                  {{ t('CRM.NAV.DEALS') }}
                  <select
                    v-model="dealId"
                    :disabled="!!requestedDealId"
                    required
                    class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 px-3 py-2"
                  >
                    <option disabled value="">
                      {{ t('CRM.PROPOSAL_LAYOUT.SELECT') }}
                    </option>
                    <option
                      v-for="deal in deals"
                      :key="deal.id"
                      :value="deal.id"
                    >
                      {{ deal.title
                      }}{{
                        deal.contact?.name ? ' — ' + deal.contact.name : ''
                      }}
                    </option>
                  </select>
                </label>
                <label
                  v-if="operatingUnits.length"
                  class="block text-sm font-medium"
                >
                  {{ t('CRM.CREATION.UNIT') }}
                  <select
                    v-model="businessUnitId"
                    required
                    class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 px-3 py-2"
                  >
                    <option value="">
                      {{ t('CRM.PROPOSAL_LAYOUT.SELECT') }}
                    </option>
                    <option
                      v-for="unit in operatingUnits"
                      :key="unit.id"
                      :value="unit.id"
                    >
                      {{ unit.name }}
                    </option>
                  </select>
                </label>
                <template v-if="origin === 'customer'">
                  <div>
                    <p class="mb-1 text-sm font-semibold">
                      {{ t('CRM.CREATION.CUSTOMER') }}
                    </p>
                    <CompanyPicker
                      v-model="companyId"
                      hide-search-when-selected
                    />
                  </div>
                  <div>
                    <div
                      class="mb-1 flex flex-wrap items-center justify-between gap-2 text-sm font-semibold"
                    >
                      <span>{{ t('CRM.CREATION.CONTACT') }}</span>
                      <button
                        type="button"
                        class="text-n-blue-11 hover:underline"
                        @click="showContactForm = true"
                      >
                        {{ t('CRM.CREATION.NEW_CONTACT') }}
                      </button>
                    </div>
                    <ContactPicker
                      v-model="contactId"
                      :company-id="companyId"
                    />
                  </div>
                </template>
                <template v-else-if="creationDeal">
                  <div class="rounded-lg bg-n-blue-2 px-3 py-2 text-sm">
                    <p class="text-xs text-n-slate-11">
                      {{ t('CRM.CREATION.CUSTOMER') }}
                    </p>
                    <p class="font-semibold">
                      {{ creationDeal.company_name || '—' }}
                    </p>
                  </div>
                  <div class="rounded-lg bg-n-blue-2 px-3 py-2 text-sm">
                    <p class="text-xs text-n-slate-11">
                      {{ t('CRM.CREATION.CONTACT') }}
                    </p>
                    <p class="font-semibold">
                      {{ creationDeal.contact?.name || '—' }}
                    </p>
                  </div>
                </template>
                <label class="block text-sm font-medium sm:col-span-2">
                  {{ t('CRM.CREATION.TITLE') }}
                  <input
                    v-model.trim="proposalForm.title"
                    :placeholder="creationDeal?.title"
                    class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 px-3 py-2"
                  />
                </label>
              </div>
            </section>

            <div
              v-show="creationSection === 'items'"
              class="grid items-start gap-4 lg:grid-cols-[2fr_minmax(14rem,1fr)]"
            >
              <section
                id="new-proposal-items"
                class="min-w-0 overflow-hidden rounded-xl border border-n-weak bg-n-solid-2"
              >
                <h4
                  class="border-b border-n-blue-5 bg-n-blue-3 px-4 py-3 font-bold"
                >
                  {{ t('CRM.PROPOSAL_LAYOUT.ITEMS') }}
                </h4>
                <div class="space-y-3 p-4">
                  <p v-if="origin === 'deal'" class="text-sm text-n-slate-11">
                    {{ t('CRM.PROPOSAL_LAYOUT.DEAL_ITEMS') }}
                  </p>
                  <fieldset
                    v-if="products.length"
                    :disabled="saving"
                    class="min-w-0 space-y-3"
                  >
                    <div
                      class="grid gap-2 sm:grid-cols-[minmax(9rem,2fr)_repeat(3,minmax(5rem,1fr))]"
                    >
                      <label class="text-xs font-medium">
                        <span id="proposal-catalog-product-label">
                          {{ t('CRM.CREATION.PRODUCTS') }}
                        </span>
                        <select
                          v-model="itemForm.product_id"
                          name="proposal-catalog-product"
                          aria-labelledby="proposal-catalog-product-label"
                          class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
                          @change="selectProduct"
                        >
                          <option value="">
                            {{ t('CRM.PROPOSAL_LAYOUT.SELECT') }}
                          </option>
                          <option
                            v-for="product in products"
                            :key="product.id"
                            :value="product.id"
                          >
                            {{ product.name }}
                          </option>
                        </select>
                      </label>
                      <label class="text-xs font-medium"
                        >{{ t('CRM.SALES_FLOW.QUANTITY')
                        }}<input
                          v-model="itemForm.quantity"
                          name="proposal-item-quantity"
                          type="number"
                          min="0.01"
                          step="0.01"
                          class="mt-1 w-full rounded-lg border border-n-weak p-2"
                      /></label>
                      <label class="text-xs font-medium"
                        >{{ t('CRM.CREATION.UNIT_PRICE')
                        }}<input
                          v-model="itemForm.unit_price"
                          type="number"
                          min="0"
                          step="0.01"
                          class="mt-1 w-full rounded-lg border border-n-weak p-2"
                      /></label>
                      <label class="text-xs font-medium"
                        >{{ t('CRM.CREATION.ITEM_DISCOUNT')
                        }}<input
                          v-model="itemForm.discount"
                          type="number"
                          min="0"
                          step="0.01"
                          class="mt-1 w-full rounded-lg border border-n-weak p-2"
                      /></label>
                    </div>
                    <button
                      type="button"
                      :disabled="!itemForm.product_id"
                      class="rounded-lg border border-n-blue-6 px-3 py-2 text-sm font-semibold text-n-blue-11"
                      @click="addCreationItem"
                    >
                      {{ t('CRM.CREATION.ADD_ITEM') }}
                    </button>
                  </fieldset>
                  <p v-else class="text-sm text-n-slate-11">
                    {{ t('CRM.PROPOSAL_LAYOUT.NO_CATALOG') }}
                  </p>
                  <div
                    v-if="draftItems.length"
                    class="overflow-x-auto rounded-lg border border-n-weak"
                  >
                    <table class="w-full min-w-[400px] text-left text-sm">
                      <thead class="bg-n-blue-2 text-xs">
                        <tr>
                          <th class="px-3 py-2">
                            {{ t('CRM.CREATION.PRODUCTS') }}
                          </th>
                          <th class="px-3 py-2 text-right">
                            {{ t('CRM.SALES_FLOW.QUANTITY') }}
                          </th>
                          <th class="px-3 py-2 text-right">
                            {{ t('CRM.CREATION.UNIT_PRICE') }}
                          </th>
                          <th class="px-3 py-2 text-right">
                            {{ t('CRM.CREATION.ITEM_DISCOUNT') }}
                          </th>
                          <th class="px-3 py-2 text-right">
                            {{ t('CRM.PROPOSAL_LAYOUT.ITEM_TOTAL') }}
                          </th>
                          <th scope="col" class="sr-only">
                            {{ t('CRM.HOMOLOGATION.ACTIONS') }}
                          </th>
                        </tr>
                      </thead>
                      <tbody class="divide-y divide-n-weak">
                        <tr
                          v-for="(item, index) in draftItems"
                          :key="
                            index < inheritedItems.length
                              ? `inherited-${item.id || index}`
                              : `added-${index}`
                          "
                        >
                          <td class="px-3 py-2 font-medium">
                            {{
                              item.product?.name ||
                              products.find(
                                product =>
                                  String(product.id) === String(item.product_id)
                              )?.name ||
                              '—'
                            }}
                            <span
                              v-if="index < inheritedItems.length"
                              class="block text-xs font-normal text-n-slate-11"
                              >{{
                                t('CRM.PROPOSAL_LAYOUT.INHERITED_ITEM')
                              }}</span
                            >
                          </td>
                          <td class="px-3 py-2 text-right tabular-nums">
                            {{ item.quantity }}
                          </td>
                          <td class="px-3 py-2 text-right">
                            <CrmValueDisplay
                              :cents="Number(item.unit_price_cents || 0)"
                            />
                          </td>
                          <td class="px-3 py-2 text-right">
                            <CrmValueDisplay
                              :cents="Number(item.discount_cents || 0)"
                            />
                          </td>
                          <td class="px-3 py-2 text-right">
                            <CrmValueDisplay :cents="draftItemTotal(item)" />
                          </td>
                          <td class="p-2 text-right">
                            <button
                              v-if="index >= inheritedItems.length"
                              type="button"
                              :disabled="saving"
                              class="rounded-lg p-1.5 text-n-ruby-11"
                              :aria-label="t('CRM.CREATION.DISCARD')"
                              @click="
                                creationItems.splice(
                                  index - inheritedItems.length,
                                  1
                                )
                              "
                            >
                              <i class="i-lucide-trash-2 size-4" />
                            </button>
                          </td>
                        </tr>
                      </tbody>
                    </table>
                  </div>
                  <p
                    v-else
                    class="rounded-lg bg-n-blue-2 p-3 text-sm text-n-slate-11"
                  >
                    {{ t('CRM.PROPOSAL_LAYOUT.NO_ITEMS') }}
                  </p>
                </div>
              </section>
              <aside
                class="overflow-hidden rounded-xl border border-n-weak bg-n-solid-2"
              >
                <h4
                  class="flex items-center gap-2 border-b border-n-blue-5 bg-n-blue-3 px-4 py-3 font-bold"
                >
                  <i
                    class="i-lucide-coins size-4 text-n-blue-11"
                    aria-hidden="true"
                  />{{ t('CRM.PROPOSAL_LAYOUT.SUMMARY') }}
                </h4>
                <div class="space-y-3 p-4 text-sm">
                  <div
                    class="flex items-center justify-between gap-2 rounded-lg bg-n-teal-3 p-3 font-semibold text-n-teal-11"
                  >
                    <span>{{ t('CRM.PROPOSAL_LAYOUT.ITEM_TOTAL') }}</span
                    ><CrmValueDisplay :cents="draftItemsTotal" />
                  </div>
                  <p class="text-xs text-n-slate-11">
                    {{ t('CRM.PROPOSAL_LAYOUT.FINANCIAL_HINT') }}
                  </p>
                  <label class="block text-xs font-medium"
                    >{{ t('CRM.PROPOSAL_LAYOUT.VALID_UNTIL')
                    }}<input
                      v-model="proposalForm.valid_until"
                      type="date"
                      class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
                  /></label>
                </div>
              </aside>
            </div>

            <section
              v-show="creationSection === 'terms'"
              id="new-proposal-terms"
              class="space-y-3 rounded-xl border border-n-weak bg-n-solid-2 p-4"
            >
              <h4 class="font-bold">{{ t('CRM.PROPOSAL_LAYOUT.TERMS') }}</h4>
              <template v-if="origin === 'customer'">
                <div class="grid gap-3 sm:grid-cols-2">
                  <label class="block text-sm"
                    >{{ t('CRM.PROPOSAL_LAYOUT.GLOBAL_DISCOUNT')
                    }}<input
                      v-model="proposalDiscount"
                      type="number"
                      min="0"
                      step="0.01"
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2"
                  /></label>
                  <label class="block text-sm"
                    >{{ t('CRM.PROPOSAL_LAYOUT.PAYMENT_TERMS') }}
                    <select
                      v-model="proposalForm.payment_condition"
                      name="proposal-payment-condition"
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2"
                    >
                      <option value="cash">
                        {{ t('CRM.PROPOSAL_LAYOUT.CASH') }}
                      </option>
                      <option value="installments">
                        {{ t('CRM.PROPOSAL_LAYOUT.INSTALLMENTS') }}
                      </option>
                      <option value="down_payment_installments">
                        {{ t('CRM.PROPOSAL_LAYOUT.WITH_DOWN_PAYMENT') }}
                      </option>
                    </select>
                  </label>
                  <label
                    v-if="proposalForm.payment_condition !== 'cash'"
                    class="block text-sm"
                    >{{ t('CRM.PROPOSAL_LAYOUT.INSTALLMENT_COUNT')
                    }}<input
                      v-model="proposalForm.installments_count"
                      name="proposal-installments-count"
                      type="number"
                      min="1"
                      max="120"
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2"
                  /></label>
                  <label
                    v-if="
                      proposalForm.payment_condition ===
                      'down_payment_installments'
                    "
                    class="block text-sm"
                    >{{ t('CRM.PROPOSAL_LAYOUT.DOWN_PAYMENT')
                    }}<input
                      v-model="proposalForm.down_payment"
                      type="number"
                      min="0"
                      step="0.01"
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2"
                  /></label>
                </div>
                <label class="block text-sm"
                  >{{ t('CRM.CREATION.NOTES')
                  }}<textarea
                    v-model="proposalForm.commercial_notes"
                    class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2"
                  />
                </label>
              </template>
              <p v-else class="text-sm text-n-slate-11">
                {{ t('CRM.PROPOSAL_LAYOUT.AFTER_DRAFT') }}
              </p>
            </section>
            <section
              v-show="creationSection === 'delivery'"
              id="new-proposal-delivery"
              class="space-y-2 rounded-xl border border-n-blue-5 bg-n-blue-2 p-4"
            >
              <h4 class="flex items-center gap-2 font-bold">
                <i
                  class="i-lucide-send size-4 text-n-blue-11"
                  aria-hidden="true"
                />{{ t('CRM.PROPOSAL_LAYOUT.DELIVERY') }}
              </h4>
              <p class="text-sm text-n-slate-11">
                {{ t('CRM.PROPOSAL_LAYOUT.DELIVERY_DRAFT_HINT') }}
              </p>
            </section>
          </div>
          <footer
            class="flex shrink-0 flex-wrap items-center justify-end gap-2 border-t border-n-blue-5 bg-n-solid-2 px-4 py-3 sm:px-6"
          >
            <button
              type="button"
              class="mr-auto rounded-lg px-3 py-2 text-sm text-n-slate-11 hover:bg-n-alpha-2"
              :disabled="saving"
              @click="creationDraft.discard"
            >
              {{ t('CRM.CREATION.DISCARD') }}
            </button>
            <button
              type="button"
              class="rounded-lg border border-n-weak px-4 py-2 text-sm"
              :disabled="saving"
              @click="closeCreationForm"
            >
              {{ t('CRM.CANCEL') }}
            </button>
            <button
              type="submit"
              :disabled="saving || !canCreateProposal"
              class="inline-flex items-center gap-2 rounded-lg border border-n-blue-6 px-4 py-2 text-sm font-semibold text-n-blue-11 disabled:opacity-50"
            >
              <i class="i-lucide-save size-4" aria-hidden="true" />{{
                t('CRM.PROPOSAL_LAYOUT.SAVE_DRAFT')
              }}
            </button>
            <button
              type="submit"
              value="review-delivery"
              :disabled="saving || !canCreateProposal"
              class="inline-flex items-center gap-2 rounded-lg bg-n-brand px-4 py-2 text-sm font-semibold text-white disabled:opacity-50"
            >
              <i class="i-lucide-send size-4" aria-hidden="true" />
              {{ t('CRM.PROPOSAL_LAYOUT.SAVE_AND_REVIEW') }}
            </button>
          </footer>
        </form>
      </dialog>
    </Teleport>

    <dialog
      v-if="selectedProposal"
      ref="proposalDialog"
      aria-labelledby="proposal-dialog-title"
      aria-modal="true"
      class="fixed inset-0 m-auto max-h-[calc(100dvh-1rem)] w-[calc(100vw-1rem)] overflow-hidden rounded-2xl border border-n-weak bg-n-surface-1 p-0 text-n-slate-12 shadow-2xl backdrop:bg-n-alpha-black1 backdrop:backdrop-blur-sm sm:max-h-[calc(100dvh-3rem)] sm:w-[calc(100vw-3rem)]"
      :class="
        editingProposal
          ? 'h-[min(42rem,calc(100dvh_-_3rem))] max-w-6xl'
          : 'h-[calc(100dvh-1rem)] max-w-[90rem] sm:h-[calc(100dvh-3rem)]'
      "
      @click.self="closeProposal()"
      @cancel.self.prevent="closeProposal()"
      @close.self="selectedProposal && closeProposal()"
    >
      <aside class="flex h-full w-full flex-col overflow-hidden bg-n-surface-1">
        <div
          class="shrink-0 border-b border-n-weak bg-gradient-to-r from-n-blue-2 via-n-solid-2 to-n-iris-2 px-5 py-4"
        >
          <div class="flex flex-wrap items-start justify-between gap-3">
            <div>
              <p
                class="text-xs font-semibold uppercase tracking-[0.16em] text-n-brand"
              >
                {{ selectedProposal.proposal_number || 'Proposta comercial' }} ·
                versão {{ selectedProposal.version_number || 1 }}
              </p>
              <h3
                id="proposal-dialog-title"
                class="mt-1 text-2xl font-bold text-n-slate-12"
              >
                {{
                  editingProposal
                    ? t('CRM.PROPOSAL_LAYOUT.EDIT')
                    : selectedProposal.title || 'Proposta comercial'
                }}
              </h3>
              <p
                v-if="editingProposal && selectedProposal.title"
                class="mt-1 text-sm font-semibold text-n-slate-12"
              >
                {{ selectedProposal.title }}
              </p>
              <ApprovalGateBadge
                v-if="!editingProposal"
                resource-key="crm.proposal_send"
                :resource-id="selectedProposal.id"
              />
              <ApprovalGateBadge
                v-if="!editingProposal"
                resource-key="crm.proposal_convert"
                :resource-id="selectedProposal.id"
              />
              <p class="mt-1 text-sm text-n-slate-10">
                {{
                  selectedProposal.customer?.name ||
                  selectedProposal.deal?.title
                }}<span v-if="selectedProposal.conversation">
                  • Conversa #{{ selectedProposal.conversation.display_id }} •
                  {{ selectedProposal.conversation.inbox_name }}</span
                >
              </p>
            </div>
            <div class="flex flex-wrap justify-end gap-2">
              <template v-if="!editingProposal">
                <button
                  type="button"
                  class="rounded-xl border border-n-weak bg-n-solid-2 px-3 py-2 text-sm font-semibold shadow-sm"
                  @click="previewProposal"
                >
                  <i class="i-lucide-eye mr-1" /> Visualizar
                </button>
                <button
                  type="button"
                  class="rounded-xl bg-n-ruby-9 px-3 py-2 text-sm font-semibold text-white shadow-sm"
                  :disabled="
                    pdfLoading || loadingDetails || saving || itemSaving
                  "
                  @click="downloadPdf()"
                >
                  <i class="i-lucide-file-text mr-1" />
                  {{
                    pdfLoading
                      ? t('CRM.PROPOSAL_PDF.LOADING')
                      : t('CRM.PROPOSAL_PDF.DOWNLOAD')
                  }}
                </button>
                <button
                  type="button"
                  class="rounded-xl bg-n-teal-9 px-3 py-2 text-sm font-semibold text-white shadow-sm"
                  @click="copyPublicLink"
                >
                  <i class="i-lucide-link mr-1" /> Copiar link
                </button>
                <button
                  v-if="
                    !selectedProposal.locked &&
                    selectedProposal.approval?.status !== 'pending'
                  "
                  type="button"
                  class="rounded-xl bg-n-amber-9 px-3 py-2 text-sm font-semibold text-n-on-amber shadow-sm disabled:opacity-100"
                  :disabled="
                    Boolean(actionWorking) ||
                    loadingDetails ||
                    saving ||
                    itemSaving
                  "
                  @click="requestApproval"
                >
                  <i class="i-lucide-shield-check mr-1" /> Solicitar aprovação
                </button>
                <button
                  type="button"
                  class="rounded-xl border border-n-weak bg-n-solid-2 px-3 py-2 text-sm font-semibold shadow-sm disabled:opacity-50"
                  :disabled="
                    Boolean(actionWorking) ||
                    loadingDetails ||
                    saving ||
                    itemSaving
                  "
                  @click="duplicateProposal"
                >
                  <i class="i-lucide-copy-plus mr-1" /> Duplicar
                </button>
                <button
                  type="button"
                  class="rounded-xl bg-n-brand px-3 py-2 text-sm font-semibold text-white shadow-sm disabled:opacity-50"
                  :disabled="loadingDetails"
                  @click="openDeliveryReview"
                >
                  <i class="i-lucide-send mr-1" aria-hidden="true" />
                  {{ t('CRM.PROPOSAL_LAYOUT.DELIVERY') }}
                </button>
                <button
                  v-if="selectedProposal.status === 'accepted'"
                  type="button"
                  class="rounded-xl bg-emerald-700 px-3 py-2 text-sm font-semibold text-white shadow-sm disabled:opacity-50"
                  :disabled="
                    Boolean(actionWorking) ||
                    loadingDetails ||
                    saving ||
                    itemSaving
                  "
                  @click="convertProposalToOrder"
                >
                  <i class="i-lucide-shopping-cart mr-1" /> Converter em pedido
                </button>
              </template>
              <button
                type="button"
                class="flex size-9 items-center justify-center rounded-xl border border-n-weak bg-n-solid-2 text-n-slate-10 shadow-sm"
                aria-label="Fechar"
                @click="closeProposal"
              >
                <i class="i-lucide-x size-5" />
              </button>
            </div>
          </div>
        </div>

        <ProposalFlowTabs
          v-if="editingProposal && !loadingDetails"
          :section="editSection"
          :label="t('CRM.PROPOSAL_LAYOUT.EDIT')"
          @select="goToEditSection"
        />
        <p
          v-if="hasUnsavedChanges || hasPendingItem || itemUpdateFailed"
          role="status"
          class="shrink-0 bg-n-amber-3 px-5 py-2 text-sm text-n-amber-11"
        >
          {{ t('CRM.PROPOSAL_PDF.UNSAVED') }}
        </p>
        <div
          v-if="!editingProposal"
          class="shrink-0 border-b border-n-weak bg-n-solid-2 px-5 py-3"
        >
          <ol class="grid grid-cols-2 gap-2 sm:grid-cols-5">
            <li
              v-for="(step, index) in proposalProgress"
              :key="step.label"
              class="flex items-center gap-2"
            >
              <span
                class="flex size-7 shrink-0 items-center justify-center rounded-full text-xs font-bold"
                :class="
                  step.complete
                    ? 'bg-n-teal-9 text-white'
                    : 'bg-n-alpha-3 text-n-slate-9'
                "
              >
                <i v-if="step.complete" class="i-lucide-check size-3.5" />
                <span v-else>{{ index + 1 }}</span>
              </span>
              <span
                class="text-sm font-medium"
                :class="step.complete ? 'text-n-slate-12' : 'text-n-slate-9'"
                >{{ step.label }}</span
              >
              <span
                v-if="index < proposalProgress.length - 1"
                class="hidden h-px flex-1 bg-n-weak sm:block"
              />
            </li>
          </ol>
        </div>

        <div
          v-if="loadingDetails"
          class="m-6 rounded-2xl border border-n-weak bg-n-solid-2 p-8 text-center text-n-slate-10 shadow-sm"
        >
          Carregando proposta…
        </div>
        <div
          v-else-if="reviewingDelivery"
          class="min-h-0 flex-1 overflow-auto p-5"
        >
          <section
            aria-labelledby="proposal-delivery-heading"
            class="overflow-hidden rounded-2xl border border-n-blue-5 bg-n-solid-2 shadow-sm"
          >
            <div
              class="flex flex-wrap items-start justify-between gap-3 border-b border-n-blue-5 bg-n-blue-2 px-4 py-3"
            >
              <div>
                <h4
                  id="proposal-delivery-heading"
                  ref="deliveryHeading"
                  tabindex="-1"
                  class="flex items-center gap-2 font-bold text-n-slate-12"
                >
                  <i
                    class="i-lucide-send size-4 text-n-blue-11"
                    aria-hidden="true"
                  />
                  {{ t('CRM.PROPOSAL_LAYOUT.DELIVERY') }}
                </h4>
                <p class="mt-1 text-sm text-n-slate-11">
                  {{ t('CRM.PROPOSAL_LAYOUT.DELIVERY_HINT') }}
                </p>
              </div>
              <button
                type="button"
                class="rounded-lg px-2 py-1 text-sm font-semibold text-n-blue-11 hover:bg-n-blue-3"
                @click="closeDeliveryReview"
              >
                {{ t('CRM.PROPOSAL_LAYOUT.BACK_TO_DATA') }}
              </button>
            </div>
            <div class="space-y-3 p-4">
              <p
                v-if="!proposalHasItems"
                class="rounded-lg bg-n-amber-2 p-3 text-sm text-n-amber-11"
              >
                {{ t('CRM.PROPOSAL_LAYOUT.DELIVERY_REQUIRES_ITEMS') }}
              </p>
              <div class="flex flex-wrap gap-2">
                <button
                  type="button"
                  class="inline-flex items-center gap-2 rounded-lg border border-n-blue-6 px-3 py-2 text-sm font-semibold text-n-blue-11 disabled:opacity-50"
                  :disabled="
                    pdfLoading ||
                    saving ||
                    itemSaving ||
                    hasUnsavedChanges ||
                    hasPendingItem ||
                    itemUpdateFailed
                  "
                  @click="downloadPdf(selectedProposal, true)"
                >
                  <i class="i-lucide-eye size-4" aria-hidden="true" />
                  {{ t('CRM.PROPOSAL_LAYOUT.PDF_PREVIEW') }}
                </button>
                <ProposalRecipientDelivery
                  :key="`${identity}:${selectedProposal.id}`"
                  :proposal-id="Number(selectedProposal.id)"
                  :public-url="publicProposalUrl(selectedProposal)"
                  :disabled="deliveryBlocked"
                  @submitted="recipientDeliverySubmitted"
                />
                <button
                  type="button"
                  class="rounded-lg bg-n-teal-9 px-3 py-2 text-sm font-semibold text-white disabled:opacity-50"
                  :disabled="deliveryBlocked"
                  @click="sendProposal('whatsapp')"
                >
                  <i class="i-lucide-message-circle mr-1" aria-hidden="true" />
                  {{
                    sendingChannel === 'whatsapp'
                      ? t('CRM.PROPOSAL_LAYOUT.SENDING')
                      : t('CRM.PROPOSAL_LAYOUT.SEND_WHATSAPP')
                  }}
                </button>
                <button
                  type="button"
                  class="rounded-lg bg-n-brand px-3 py-2 text-sm font-semibold text-white disabled:opacity-50"
                  :disabled="deliveryBlocked"
                  @click="sendProposal('email')"
                >
                  <i class="i-lucide-mail mr-1" aria-hidden="true" />
                  {{
                    sendingChannel === 'email'
                      ? t('CRM.PROPOSAL_LAYOUT.SENDING')
                      : t('CRM.PROPOSAL_LAYOUT.SEND_EMAIL')
                  }}
                </button>
              </div>
              <div
                v-if="pdfPreviewUrl"
                class="overflow-hidden rounded-xl border border-n-weak"
              >
                <div
                  class="flex items-center justify-between bg-n-blue-2 px-3 py-2"
                >
                  <span class="text-sm font-semibold">{{
                    t('CRM.PROPOSAL_LAYOUT.PDF_PREVIEW')
                  }}</span>
                  <button
                    type="button"
                    class="rounded-lg px-2 py-1 text-sm text-n-blue-11 hover:bg-n-blue-3"
                    @click="closePdfPreview"
                  >
                    {{ t('CRM.CREATION.CLOSE') }}
                  </button>
                </div>
                <iframe
                  :src="pdfPreviewUrl"
                  :title="t('CRM.PROPOSAL_LAYOUT.PDF_PREVIEW')"
                  class="block h-[55dvh] w-full"
                />
              </div>
            </div>
          </section>
        </div>
        <div
          v-else
          ref="detailBody"
          class="grid min-h-0 flex-1 content-start gap-5 overflow-auto p-5"
          :class="{
            'xl:grid-cols-[minmax(0,1fr)_340px]':
              !editingProposal || editSection === 'items',
          }"
        >
          <div
            v-if="!editingProposal"
            class="grid gap-3 rounded-2xl border border-n-weak bg-n-solid-2 p-4 shadow-sm sm:grid-cols-2 lg:grid-cols-4 xl:col-span-2 xl:grid-cols-7"
          >
            <div>
              <p class="text-xs text-n-slate-10">Status</p>
              <CrmStatusBadge class="mt-1" :value="selectedProposal.status" />
              <p
                v-if="
                  selectedProposal.status === 'draft' &&
                  selectedProposal.approval?.status === 'approved'
                "
                class="mt-1 text-xs font-medium text-n-teal-11"
              >
                {{ $t('CRM.PROPOSALS.APPROVED_READY') }}
              </p>
            </div>
            <div>
              <p class="text-xs text-n-slate-10">Implantação</p>
              <CrmValueDisplay
                class="mt-1 font-semibold text-n-blue-11"
                :cents="selectedProposal.implementation_cents"
              />
            </div>
            <div>
              <p class="text-xs text-n-slate-10">Mensalidade</p>
              <CrmValueDisplay
                class="mt-1 font-semibold text-n-iris-11"
                :cents="selectedProposal.monthly_cents"
              />
            </div>
            <div>
              <p class="text-xs text-n-slate-10">Descontos</p>
              <CrmValueDisplay
                class="mt-1 font-semibold text-n-amber-11"
                :cents="selectedProposal.total_discount_cents"
              />
            </div>
            <div>
              <p class="text-xs text-n-slate-10">Total no primeiro mês</p>
              <CrmValueDisplay
                class="mt-1 font-bold text-n-teal-11"
                :cents="selectedProposal.total_first_month_cents"
              />
            </div>
            <div>
              <p class="text-xs text-n-slate-10">Recorrência mensal</p>
              <CrmValueDisplay
                class="mt-1 font-semibold text-n-teal-11"
                :cents="selectedProposal.recurring_monthly_cents"
              />
            </div>
            <div>
              <p class="text-xs text-n-slate-10">Acompanhamento</p>
              <p class="mt-1 text-sm font-semibold text-n-slate-12">
                {{ selectedProposal.viewed_count || 0 }} visualizações
              </p>
              <p class="text-xs text-n-slate-10">
                Válida até
                {{ selectedProposal.valid_until_display || 'não definida' }}
              </p>
            </div>
          </div>

          <form
            v-show="
              !editingProposal || ['client', 'terms'].includes(editSection)
            "
            class="rounded-2xl border border-n-weak bg-n-solid-2 p-5 shadow-sm"
            :class="{ 'xl:col-start-1 xl:row-start-2': !editingProposal }"
            @submit.prevent="
              editingProposal ? saveEditedProposal(false) : saveCommercialData()
            "
          >
            <section
              v-if="
                !editingProposal &&
                selectedProposal.financials?.financial_version >= 3 &&
                selectedProposal.financials.recurring_months_count > 0
              "
              class="mb-4 rounded-xl bg-n-blue-2 p-4"
              data-testid="proposal-fixed-recurrence"
            >
              <p class="font-semibold">
                {{ selectedProposal.financials.recurring_months_count }}
                mensalidades de R$
                {{
                  moneyInput(
                    selectedProposal.financials.recurring_monthly_cents
                  ).replace('.', ',')
                }}
              </p>
              <p>
                Total previsto das mensalidades: R$
                {{
                  moneyInput(
                    selectedProposal.financials.recurring_total_cents
                  ).replace('.', ',')
                }}
              </p>
              <p class="text-sm">
                As parcelas dos valores únicos são independentes. Mensalidades
                não são divididas pela vigência. A quantidade do item representa
                unidades ou licenças.
              </p>
            </section>
            <div class="mb-4 flex flex-wrap items-center justify-between gap-3">
              <div>
                <h4 class="font-bold text-n-slate-12">
                  {{
                    editingProposal
                      ? t(
                          editSection === 'client'
                            ? 'CRM.PROPOSAL_LAYOUT.CLIENT'
                            : 'CRM.PROPOSAL_LAYOUT.TERMS'
                        )
                      : 'Conteúdo e condições comerciais'
                  }}
                </h4>
                <p class="text-xs text-n-slate-10">
                  Dados usados na visualização, no PDF, no envio e no aceite
                  digital.
                </p>
              </div>
              <button
                v-if="!editingProposal"
                :disabled="saving || loadingDetails || selectedProposal.locked"
                class="rounded-lg bg-n-brand px-4 py-2 text-sm font-semibold text-white disabled:opacity-50"
              >
                <i class="i-lucide-save mr-1" /> Salvar alterações
              </button>
            </div>

            <div
              v-if="selectedProposal.locked"
              class="mb-4 rounded-xl border border-n-amber-6 bg-n-amber-2 p-3 text-sm font-medium text-n-amber-11"
            >
              <i class="i-lucide-lock-keyhole mr-1" /> Esta proposta foi aceita
              e está bloqueada. Use “Duplicar” para criar uma nova versão
              editável.
            </div>

            <fieldset
              :disabled="selectedProposal.locked || itemSaving"
              class="space-y-6 disabled:opacity-70"
            >
              <section v-show="!editingProposal || editSection === 'client'">
                <p v-if="editingProposal" class="mb-3 text-sm text-n-slate-11">
                  {{
                    selectedProposal.deal?.title ||
                    selectedProposal.customer?.name
                  }}
                </p>
                <h5 v-else class="mb-3 text-sm font-bold text-n-slate-12">
                  Identificação e conteúdo
                </h5>
                <div class="grid gap-4 md:grid-cols-2">
                  <label
                    v-if="isAdmin"
                    class="text-sm font-medium text-n-slate-11"
                  >
                    Responsável da proposta
                    <select
                      v-model="proposalForm.owner_id"
                      class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-2 px-3 py-2"
                    >
                      <option value="">Responsável atual</option>
                      <option
                        v-for="agent in agents"
                        :key="agent.id"
                        :value="agent.id"
                      >
                        {{ agent.name || agent.email }}
                      </option>
                    </select>
                  </label>
                  <div
                    class="rounded-xl border border-n-weak bg-n-alpha-2 p-3 text-sm"
                  >
                    <span
                      class="block text-xs font-semibold uppercase text-n-slate-9"
                      >Responsável salvo</span
                    >
                    <strong class="mt-1 block text-n-slate-12">{{
                      selectedProposal.owner?.name || 'Não definido'
                    }}</strong>
                  </div>
                  <label
                    class="text-sm font-medium text-n-slate-11 md:col-span-2"
                  >
                    Título
                    <input
                      v-model="proposalForm.title"
                      :disabled="selectedProposal.locked || itemSaving"
                      required
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2"
                    />
                  </label>
                  <label
                    class="text-sm font-medium text-n-slate-11 md:col-span-2"
                  >
                    Descrição da solução
                    <textarea
                      v-model="proposalForm.solution_description"
                      :disabled="selectedProposal.locked || itemSaving"
                      rows="4"
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2"
                    />
                  </label>
                </div>
              </section>
              <section v-show="!editingProposal || editSection === 'terms'">
                <div class="grid gap-4 md:grid-cols-2">
                  <label
                    class="flex items-center justify-between gap-3 rounded-xl border border-n-weak bg-n-alpha-2 p-3 text-sm font-medium text-n-slate-11 md:col-span-2"
                  >
                    <span
                      ><strong class="block text-n-slate-12"
                        >Sem mensalidade</strong
                      ><span class="text-xs text-n-slate-9"
                        >Quando marcado, a proposta não possui cobrança
                        recorrente.</span
                      ></span
                    >
                    <input
                      v-model="withoutMonthlyFee"
                      type="checkbox"
                      class="size-5 accent-emerald-600"
                    />
                  </label>
                  <label
                    v-if="proposalForm.has_monthly_fee"
                    class="text-sm font-medium text-n-slate-11"
                  >
                    Mensalidade (R$)
                    <input
                      v-model="proposalForm.monthly"
                      type="number"
                      min="0"
                      step="0.01"
                      :readonly="selectedProposal.items_count > 0"
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2 read-only:bg-n-alpha-2"
                    />
                    <span
                      v-if="selectedProposal.items_count > 0"
                      class="mt-1 block text-xs text-n-slate-9"
                    >
                      Calculada automaticamente pelos itens recorrentes.
                    </span>
                  </label>
                  <label
                    v-if="proposalForm.shipping_mode === 'separate'"
                    class="text-sm font-medium text-n-slate-11"
                  >
                    Frete (R$)
                    <input
                      v-model="proposalForm.shipping"
                      type="number"
                      min="0"
                      step="0.01"
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2"
                    />
                  </label>
                  <label class="text-sm font-medium text-n-slate-11">
                    Condição do frete
                    <select
                      v-model="proposalForm.shipping_mode"
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2"
                    >
                      <option value="not_applicable">Sem frete</option>
                      <option value="included">Incluso</option>
                      <option value="separate">Cobrado à parte</option>
                    </select>
                  </label>
                  <label
                    v-if="proposalForm.shipping_mode === 'separate'"
                    class="flex items-center gap-2 rounded-xl border border-n-weak p-3 text-sm font-medium text-n-slate-11 md:col-span-2"
                  >
                    <input
                      v-model="proposalForm.shipping_in_installments"
                      type="checkbox"
                      class="size-4 accent-n-brand"
                    />
                    Incluir o frete no valor parcelável
                  </label>
                  <label class="text-sm font-medium text-n-slate-11">
                    {{
                      selectedProposal.financial_version >= 3
                        ? 'Condição dos valores únicos'
                        : 'Condição de pagamento'
                    }}
                    <select
                      v-model="proposalForm.payment_condition"
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2"
                    >
                      <option value="cash">À vista</option>
                      <option value="down_payment_installments">
                        Entrada + parcelas
                      </option>
                      <option value="installments">
                        Parcelado sem entrada
                      </option>
                    </select>
                  </label>
                  <label
                    v-if="
                      proposalForm.payment_condition ===
                      'down_payment_installments'
                    "
                    class="text-sm font-medium text-n-slate-11"
                  >
                    Entrada (R$)
                    <input
                      v-model="proposalForm.down_payment"
                      type="number"
                      min="0"
                      step="0.01"
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2"
                    />
                  </label>
                  <label
                    v-if="proposalForm.payment_condition !== 'cash'"
                    class="text-sm font-medium text-n-slate-11"
                  >
                    {{
                      selectedProposal.financial_version >= 3
                        ? 'Parcelas dos valores únicos'
                        : 'Quantidade de parcelas'
                    }}
                    <input
                      v-model.number="proposalForm.installments_count"
                      type="number"
                      min="1"
                      max="60"
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2"
                    />
                  </label>
                  <div
                    v-if="proposalForm.payment_condition !== 'cash'"
                    class="rounded-xl border border-emerald-200 bg-emerald-50 p-3 text-sm"
                  >
                    <span
                      class="block text-xs font-semibold uppercase text-emerald-700"
                      >Parcelamento calculado</span
                    >
                    <strong class="mt-1 block text-emerald-800">{{
                      installmentPreview || 'Salve para calcular as parcelas'
                    }}</strong>
                  </div>
                  <label class="text-sm font-medium text-n-slate-11">
                    Implantação (R$)
                    <input
                      v-model="proposalForm.implementation"
                      type="number"
                      min="0"
                      step="0.01"
                      :readonly="selectedProposal.items_count > 0"
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2 read-only:bg-n-alpha-2"
                    />
                    <span
                      v-if="selectedProposal.items_count > 0"
                      class="mt-1 block text-xs text-n-slate-9"
                    >
                      Calculada automaticamente pelos itens e setups.
                    </span>
                  </label>
                  <label class="text-sm font-medium text-n-slate-11">
                    Validade
                    <input
                      v-model="proposalForm.valid_until"
                      :disabled="selectedProposal.locked || itemSaving"
                      type="date"
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2"
                    />
                  </label>
                  <label class="text-sm font-medium text-n-slate-11">
                    Vigência (meses)
                    <input
                      v-model.number="proposalForm.term_months"
                      type="number"
                      min="1"
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2"
                    />
                  </label>
                  <label
                    class="text-sm font-medium text-n-slate-11 md:col-span-2"
                  >
                    Observações comerciais
                    <textarea
                      v-model="proposalForm.commercial_notes"
                      :disabled="selectedProposal.locked || itemSaving"
                      rows="4"
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2"
                    />
                  </label>
                  <label
                    class="text-sm font-medium text-n-slate-11 md:col-span-2"
                  >
                    Próximos passos
                    <textarea
                      v-model="proposalForm.next_steps"
                      :disabled="selectedProposal.locked || itemSaving"
                      rows="5"
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2"
                    />
                  </label>
                </div>
              </section>

              <section
                v-show="!editingProposal || editSection === 'terms'"
                class="border-t border-n-weak pt-5"
              >
                <h5 class="mb-3 text-sm font-bold text-n-slate-12">
                  Empresa emissora e faturamento
                </h5>
                <div class="grid gap-4 md:grid-cols-2 xl:grid-cols-3">
                  <label class="text-sm font-medium text-n-slate-11">
                    Empresa emissora
                    <input
                      v-model="proposalForm.issuer_company_name"
                      :disabled="!!selectedProposal.issuer_company_id"
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2"
                    />
                  </label>
                  <label class="text-sm font-medium text-n-slate-11">
                    CNPJ da emissora
                    <input
                      v-model="proposalForm.issuer_tax_id"
                      :disabled="!!selectedProposal.issuer_company_id"
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2"
                      placeholder="00.000.000/0000-00"
                    />
                  </label>
                  <label class="text-sm font-medium text-n-slate-11">
                    Unidade JRC
                    <input
                      v-model="proposalForm.issuer_unit"
                      :disabled="!!selectedProposal.issuer_company_id"
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2"
                    />
                  </label>
                  <label class="text-sm font-medium text-n-slate-11">
                    Forma de pagamento
                    <select
                      v-model="proposalForm.payment_method"
                      class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-2 px-3 py-2"
                    >
                      <option value="">Definir depois</option>
                      <option value="boleto">Boleto</option>
                      <option value="pix">PIX</option>
                      <option value="transferencia">Transferência</option>
                      <option value="cartao">Cartão</option>
                    </select>
                  </label>
                  <label class="text-sm font-medium text-n-slate-11">
                    Dia do vencimento
                    <input
                      v-model.number="proposalForm.billing_day"
                      type="number"
                      min="1"
                      max="31"
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2"
                    />
                  </label>
                  <label class="text-sm font-medium text-n-slate-11">
                    Primeiro faturamento após (dias)
                    <input
                      v-model.number="proposalForm.first_billing_days"
                      type="number"
                      min="0"
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2"
                    />
                  </label>
                  <label class="text-sm font-medium text-n-slate-11">
                    Índice de reajuste anual
                    <input
                      v-model="proposalForm.annual_adjustment_index"
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2"
                      placeholder="IPCA"
                    />
                  </label>
                  <label class="text-sm font-medium text-n-slate-11">
                    Renovação
                    <select
                      v-model="proposalForm.renewal_type"
                      class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-2 px-3 py-2"
                    >
                      <option value="automatic">Automática</option>
                      <option value="manual">Manual</option>
                      <option value="none">Sem renovação</option>
                    </select>
                  </label>
                  <label class="text-sm font-medium text-n-slate-11">
                    Multa de cancelamento (%)
                    <input
                      v-model.number="proposalForm.cancellation_penalty_percent"
                      type="number"
                      min="0"
                      max="100"
                      step="0.01"
                      class="mt-1 w-full rounded-lg border border-n-weak px-3 py-2"
                    />
                  </label>
                </div>
                <div class="mt-4 grid gap-3 sm:grid-cols-2">
                  <label
                    class="flex items-center justify-between gap-3 rounded-xl border border-n-weak p-3"
                  >
                    <span>
                      <span class="block text-sm font-semibold text-n-slate-12"
                        >Impostos inclusos</span
                      >
                      <span class="text-xs text-n-slate-10"
                        >Indica como os valores serão apresentados.</span
                      >
                    </span>
                    <input
                      v-model="proposalForm.taxes_included"
                      type="checkbox"
                      class="size-5 accent-n-teal-9"
                    />
                  </label>
                  <label
                    class="flex items-center justify-between gap-3 rounded-xl border border-n-weak p-3"
                  >
                    <span>
                      <span class="block text-sm font-semibold text-n-slate-12"
                        >Acompanhamento automático</span
                      >
                      <span class="text-xs text-n-slate-10"
                        >Registrar lembrete após o envio.</span
                      >
                    </span>
                    <input
                      v-model="proposalForm.follow_up_enabled"
                      type="checkbox"
                      class="size-5 accent-n-iris-9"
                    />
                  </label>
                </div>
                <label
                  v-if="proposalForm.follow_up_enabled"
                  class="mt-4 block text-sm font-medium text-n-slate-11"
                >
                  Acompanhamento após (dias)
                  <input
                    v-model.number="proposalForm.follow_up_days"
                    type="number"
                    min="0"
                    class="mt-1 w-full max-w-xs rounded-lg border border-n-weak px-3 py-2"
                  />
                </label>
              </section>
            </fieldset>
          </form>

          <div
            v-show="!editingProposal || editSection === 'items'"
            class="rounded-2xl border border-n-weak bg-n-solid-2 p-5 shadow-sm"
            :class="{ 'xl:col-start-1 xl:row-start-3': !editingProposal }"
          >
            <div class="mb-4">
              <h4 class="font-bold text-n-slate-12">
                {{
                  editingProposal
                    ? t('CRM.PROPOSAL_LAYOUT.ITEMS')
                    : 'Produtos e descontos'
                }}
              </h4>
              <p class="text-xs text-n-slate-10">
                Os produtos do negócio entram automaticamente; você pode ajustar
                quantidade, preço e desconto antes do envio.
              </p>
            </div>
            <form
              v-if="!selectedProposal.locked"
              class="grid gap-3 md:grid-cols-[1fr_110px_140px_auto]"
              @submit.prevent="addItem"
            >
              <select
                v-model="itemForm.product_id"
                :disabled="selectedProposal.locked || itemSaving"
                required
                class="rounded-lg border border-n-weak bg-n-solid-2 px-3 py-2 text-sm"
                @change="selectProduct"
              >
                <option disabled value="">Adicionar produto</option>
                <option
                  v-for="product in products"
                  :key="product.id"
                  :value="product.id"
                >
                  {{ product.name }} {{ product.sku ? `(${product.sku})` : '' }}
                </option>
              </select>
              <input
                v-model.number="itemForm.quantity"
                :disabled="selectedProposal.locked || itemSaving"
                min="1"
                required
                type="number"
                class="rounded-lg border border-n-weak px-3 py-2 text-sm"
                placeholder="Qtd"
              />
              <input
                v-model="itemForm.unit_price"
                :disabled="selectedProposal.locked || itemSaving"
                min="0"
                step="0.01"
                required
                type="number"
                class="rounded-lg border border-n-weak px-3 py-2 text-sm"
                placeholder="Preço"
              />
              <button
                type="submit"
                :disabled="itemSaving || selectedProposal.locked"
                class="rounded-lg bg-n-brand px-4 py-2 text-sm font-semibold text-white disabled:opacity-50"
              >
                + Adicionar
              </button>
              <CommercialGratuityFields
                v-model="itemForm.commercial_gratuity"
                class="md:col-span-4"
                :disabled="itemSaving"
              />
            </form>

            <div class="mt-4 overflow-auto rounded-xl border border-n-weak">
              <table class="min-w-full divide-y divide-n-weak text-sm">
                <thead
                  class="bg-n-alpha-2 text-left text-xs uppercase text-n-slate-10"
                >
                  <tr>
                    <th class="px-4 py-3">Produto</th>
                    <th class="px-4 py-3 text-right">Qtd</th>
                    <th class="px-4 py-3 text-right">Preço unitário</th>
                    <th class="px-4 py-3 text-right">Desconto</th>
                    <th class="px-4 py-3 text-right">Total no primeiro mês</th>
                    <th class="px-4 py-3" />
                  </tr>
                </thead>
                <tbody class="divide-y divide-n-weak">
                  <tr v-if="!selectedProposal.items?.length">
                    <td
                      colspan="6"
                      class="px-4 py-8 text-center text-n-slate-10"
                    >
                      Nenhum produto adicionado.
                    </td>
                  </tr>
                  <tr v-for="item in selectedProposal.items" :key="item.id">
                    <td class="px-4 py-3">
                      <p class="font-medium text-n-slate-12">
                        {{ item.name_snapshot }}
                      </p>
                      <form
                        v-if="!selectedProposal.locked"
                        class="mt-3 space-y-2"
                        @submit.prevent="updateItem(item)"
                      >
                        <CommercialGratuityFields
                          v-model="item.commercial_gratuity"
                          :disabled="itemSaving"
                        />
                        <button
                          type="submit"
                          :disabled="itemSaving"
                          class="rounded-lg border border-n-weak px-3 py-2 text-sm"
                        >
                          {{ t('CRM.GRATUITY.SAVE') }}
                        </button>
                      </form>
                      <p
                        v-if="item.product?.sku"
                        class="text-xs text-n-slate-10"
                      >
                        SKU {{ item.product.sku }}
                      </p>
                      <div class="mt-2 flex flex-wrap gap-1 text-[11px]">
                        <span
                          class="rounded-full bg-n-iris-3 px-2 py-0.5 text-n-iris-11"
                        >
                          {{ billingLabel(item.billing_model) }}
                        </span>
                        <span
                          v-if="item.setup_fee_cents"
                          class="rounded-full bg-n-blue-3 px-2 py-0.5 text-n-blue-11"
                        >
                          Implantação
                          <CrmValueDisplay :cents="item.setup_fee_cents" />
                        </span>
                        <span
                          v-if="item.included_quantity"
                          class="rounded-full bg-n-teal-3 px-2 py-0.5 text-n-teal-11"
                        >
                          {{ item.included_quantity }}
                          {{ item.included_unit || 'incluídos' }}
                        </span>
                      </div>
                    </td>
                    <td class="px-4 py-3 text-right">
                      <input
                        v-model.number="item.quantity"
                        min="1"
                        type="number"
                        class="w-20 rounded border border-n-weak px-2 py-1 text-right"
                        :disabled="selectedProposal.locked || itemSaving"
                        @change="updateItem(item)"
                      />
                    </td>
                    <td class="px-4 py-3 text-right">
                      <input
                        :value="moneyInput(item.unit_price_cents)"
                        min="0"
                        step="0.01"
                        type="number"
                        class="w-28 rounded border border-n-weak px-2 py-1 text-right"
                        :disabled="selectedProposal.locked || itemSaving"
                        @change="updateItemPrice(item, $event.target.value)"
                      />
                    </td>
                    <td class="px-4 py-3 text-right">
                      <input
                        :value="moneyInput(item.discount_cents)"
                        min="0"
                        step="0.01"
                        type="number"
                        class="w-24 rounded border border-n-weak px-2 py-1 text-right"
                        :disabled="selectedProposal.locked || itemSaving"
                        @change="updateItemDiscount(item, $event.target.value)"
                      />
                    </td>
                    <td class="px-4 py-3 text-right font-semibold">
                      <CrmValueDisplay :cents="item.initial_total_cents" />
                      <p
                        v-if="item.recurring_total_cents"
                        class="mt-1 text-xs font-normal text-n-teal-11"
                      >
                        Recorrência
                        <CrmValueDisplay :cents="item.recurring_total_cents" />
                      </p>
                    </td>
                    <td class="px-4 py-3 text-right">
                      <button
                        v-if="!selectedProposal.locked"
                        type="button"
                        class="rounded-lg border border-n-weak px-3 py-1.5 text-xs text-n-ruby-11 disabled:opacity-40"
                        :disabled="selectedProposal.locked || itemSaving"
                        @click="removeItem(item)"
                      >
                        Remover
                      </button>
                    </td>
                  </tr>
                </tbody>
              </table>
            </div>

            <div
              class="ml-auto mt-4 grid w-full max-w-sm gap-2 rounded-xl bg-n-alpha-2 p-4"
            >
              <label class="text-sm font-medium text-n-slate-11"
                >Desconto comercial adicional (R$)</label
              ><input
                v-model="proposalDiscount"
                type="number"
                min="0"
                step="0.01"
                class="rounded-lg border border-n-weak px-3 py-2"
                :disabled="selectedProposal.locked || itemSaving"
              />
              <p class="text-xs text-n-slate-10">
                Aplicado depois dos descontos individuais dos produtos. Clique
                em Salvar no bloco comercial antes do envio.
              </p>
            </div>
          </div>

          <div
            v-if="editingProposal && editSection === 'items'"
            class="self-start overflow-hidden rounded-xl border border-n-weak bg-n-solid-2"
          >
            <h4
              class="border-b border-n-blue-5 bg-n-blue-3 px-4 py-3 font-bold"
            >
              {{ t('CRM.PROPOSAL_LAYOUT.SUMMARY') }}
            </h4>
            <div class="space-y-3 p-4 text-sm">
              <div
                class="flex items-center justify-between gap-2 rounded-lg bg-n-teal-3 p-3 font-semibold text-n-teal-11"
              >
                <span>{{ t('CRM.PROPOSAL_LAYOUT.FIRST_MONTH_TOTAL') }}</span>
                <CrmValueDisplay
                  :cents="selectedProposal.total_first_month_cents"
                />
              </div>
              <label class="block text-xs font-medium">
                {{ t('CRM.PROPOSAL_LAYOUT.VALID_UNTIL') }}
                <input
                  v-model="proposalForm.valid_until"
                  type="date"
                  class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
                />
              </label>
            </div>
          </div>

          <div
            v-if="!editingProposal"
            class="rounded-2xl border border-n-weak bg-n-solid-2 p-5 shadow-sm xl:col-start-2 xl:row-start-2"
          >
            <h4 class="font-bold text-n-slate-12">Resumo e entrega</h4>
            <div class="mt-4 space-y-4 text-sm">
              <div>
                <p class="text-xs text-n-slate-10">Cliente</p>
                <p class="mt-1 font-semibold">
                  {{
                    selectedProposal.customer?.name || 'Sem cliente vinculado'
                  }}
                </p>
              </div>
              <div>
                <p class="text-xs text-n-slate-10">WhatsApp / telefone</p>
                <p class="mt-1 font-semibold">
                  {{
                    selectedProposal.customer?.phone_number || 'Não cadastrado'
                  }}
                </p>
              </div>
              <div>
                <p class="text-xs text-n-slate-10">E-mail</p>
                <p class="mt-1 break-all font-semibold">
                  {{ selectedProposal.customer?.email || 'Não cadastrado' }}
                </p>
              </div>
              <div class="border-t border-n-weak pt-4">
                <p class="text-xs text-n-slate-10">Total no primeiro mês</p>
                <CrmValueDisplay
                  class="mt-1 text-xl font-bold text-n-teal-11"
                  :cents="selectedProposal.total_first_month_cents"
                />
                <p class="mt-2 text-xs text-n-slate-10">Recorrência mensal</p>
                <CrmValueDisplay
                  class="mt-1 font-semibold text-n-teal-11"
                  :cents="selectedProposal.recurring_monthly_cents"
                />
              </div>
            </div>
            <p class="mt-4 text-xs leading-5 text-n-slate-10">
              O envio usa primeiro a conversa já vinculada ao negócio. Se o
              canal escolhido não for o da conversa vinculada, o sistema procura
              outra conversa existente do mesmo cliente nesse canal. O envio
              fica registrado na conversa e na timeline do CRM.
            </p>
            <p
              v-if="selectedProposal.viewed_at_display"
              class="mt-3 rounded-xl bg-n-teal-3 p-3 text-sm font-semibold text-n-teal-11"
            >
              Visualizada em {{ selectedProposal.viewed_at_display }}
            </p>
          </div>

          <div
            v-if="!editingProposal"
            class="rounded-2xl border border-n-weak bg-n-solid-2 p-5 shadow-sm xl:col-start-2 xl:row-start-3"
          >
            <div class="flex items-center justify-between gap-3">
              <div>
                <h4 class="font-bold text-n-slate-12">Aprovação interna</h4>
                <p class="text-xs text-n-slate-10">
                  Comercial, financeiro e técnico antes do envio.
                </p>
              </div>
              <span
                class="rounded-full bg-n-amber-3 px-2.5 py-1 text-xs font-semibold text-n-amber-11"
              >
                {{
                  selectedProposal.approval?.status_display || 'Não requerida'
                }}
              </span>
            </div>

            <div class="mt-4 space-y-3">
              <div
                v-for="approvalItem in [
                  { key: 'commercial', label: 'Comercial' },
                  { key: 'financial', label: 'Financeira' },
                  { key: 'technical', label: 'Técnica' },
                ]"
                :key="approvalItem.key"
                class="rounded-xl border border-n-weak p-3"
              >
                <div class="flex items-center justify-between gap-3">
                  <span class="text-sm font-semibold text-n-slate-12">{{
                    approvalItem.label
                  }}</span>
                  <span
                    class="rounded-full px-2 py-0.5 text-xs font-semibold"
                    :class="
                      selectedProposal.approval?.[approvalItem.key] ===
                      'approved'
                        ? 'bg-n-teal-3 text-n-teal-11'
                        : selectedProposal.approval?.[approvalItem.key] ===
                            'rejected'
                          ? 'bg-n-ruby-3 text-n-ruby-11'
                          : selectedProposal.approval?.[approvalItem.key] ===
                              'pending'
                            ? 'bg-n-amber-3 text-n-amber-11'
                            : 'bg-n-alpha-3 text-n-slate-10'
                    "
                  >
                    {{
                      selectedProposal.approval?.[
                        `${approvalItem.key}_display`
                      ] || 'Não requerida'
                    }}
                  </span>
                </div>
                <div
                  v-if="
                    isAdmin &&
                    selectedProposal.approval?.[approvalItem.key] === 'pending'
                  "
                  class="mt-3 flex gap-2"
                >
                  <button
                    type="button"
                    class="flex-1 rounded-lg bg-n-teal-9 px-3 py-2 text-xs font-semibold text-white disabled:opacity-50"
                    :disabled="
                      Boolean(actionWorking) ||
                      loadingDetails ||
                      saving ||
                      itemSaving
                    "
                    @click="updateApproval(approvalItem.key, 'approved')"
                  >
                    Aprovar
                  </button>
                  <button
                    type="button"
                    class="flex-1 rounded-lg border border-n-ruby-7 px-3 py-2 text-xs font-semibold text-n-ruby-11 disabled:opacity-50"
                    :disabled="
                      Boolean(actionWorking) ||
                      loadingDetails ||
                      saving ||
                      itemSaving
                    "
                    @click="updateApproval(approvalItem.key, 'rejected')"
                  >
                    Reprovar
                  </button>
                </div>
              </div>
            </div>

            <div
              v-if="selectedProposal.acceptance?.name"
              class="mt-4 rounded-xl bg-n-teal-2 p-3"
            >
              <p class="text-xs font-semibold uppercase text-n-teal-11">
                Aceite digital
              </p>
              <p class="mt-1 text-sm font-semibold text-n-slate-12">
                {{ selectedProposal.acceptance.name }}
              </p>
              <p class="text-xs text-n-slate-10">
                Documento {{ selectedProposal.acceptance.document }} ·
                {{ selectedProposal.acceptance.accepted_at_display }}
              </p>
            </div>
          </div>
        </div>
        <footer
          v-if="editingProposal && !loadingDetails"
          class="flex shrink-0 flex-wrap justify-end gap-2 border-t border-n-blue-5 bg-n-solid-2 px-4 py-3 sm:px-6"
        >
          <button
            type="button"
            class="rounded-lg border border-n-weak px-4 py-2 text-sm"
            :disabled="saving || itemSaving || Boolean(sendingChannel)"
            @click="closeProposal()"
          >
            {{ t('CRM.CANCEL') }}
          </button>
          <button
            type="button"
            class="rounded-lg border border-n-blue-6 px-4 py-2 text-sm font-semibold text-n-blue-11 disabled:opacity-50"
            :disabled="saving || itemSaving || Boolean(sendingChannel)"
            @click="saveEditedProposal(false)"
          >
            {{ t('CRM.PROPOSAL_LAYOUT.SAVE_CHANGES') }}
          </button>
          <button
            v-if="!reviewingDelivery"
            type="button"
            class="rounded-lg bg-n-brand px-4 py-2 text-sm font-semibold text-white disabled:opacity-50"
            :disabled="saving || itemSaving"
            @click="saveEditedProposal(true)"
          >
            {{ t('CRM.PROPOSAL_LAYOUT.SAVE_AND_REVIEW') }}
          </button>
        </footer>
      </aside>
    </dialog>
  </div>
  <ContactCreateModal
    v-if="showForm && showContactForm"
    :teleport-to="creationDialog"
    :company-id="companyId"
    @close="showContactForm = false"
    @created="
      contact => {
        contactId = contact.id;
        showContactForm = false;
      }
    "
  />
</template>
