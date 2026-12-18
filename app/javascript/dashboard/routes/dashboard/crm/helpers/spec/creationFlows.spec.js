import { shallowMount, mount, flushPromises } from '@vue/test-utils';
import { createStore } from 'vuex';
import { ref } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import {
  dealsAPI,
  pipelinesAPI,
  stagesAPI,
  productsAPI,
  proposalsAPI,
} from 'dashboard/api/crm';
import CustomerAPI from 'dashboard/api/jrcCustomers';
import ContactsAPI from 'dashboard/api/contacts';
import AgentsAPI from 'dashboard/api/agents';
import DealsIndex from '../../views/deals/DealsIndex.vue';
import ProposalsIndex from '../../views/proposals/ProposalsIndex.vue';
import ContactPicker from '../../../jrcCustomers/components/ContactPicker.vue';
import ContactCreateModal from '../../../jrcCustomers/components/ContactCreateModal.vue';
import { draftKey, readDraft, saveDraft } from '../formDrafts';

vi.mock('vue-router', () => ({ useRoute: vi.fn(), useRouter: vi.fn() }));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
vi.mock('../../../jrcProjects/useProjects', () => ({
  useProjects: () => ({ projectText: value => value, enabled: ref(true) }),
}));
vi.mock('dashboard/api/crm', () => ({
  dealsAPI: { list: vi.fn(), show: vi.fn(), create: vi.fn() },
  pipelinesAPI: { list: vi.fn() },
  stagesAPI: { list: vi.fn() },
  productsAPI: { list: vi.fn() },
  proposalsAPI: {
    create: vi.fn(),
    show: vi.fn(),
    creationOptions: vi.fn(),
    sendProposal: vi.fn(),
  },
}));
vi.mock('dashboard/api/contacts', () => ({
  default: { get: vi.fn().mockResolvedValue({ data: { payload: [] } }) },
}));
vi.mock('dashboard/api/agents', () => ({
  default: { get: vi.fn().mockResolvedValue({ data: [] }) },
}));
vi.mock('dashboard/api/contacts', () => ({
  default: { get: vi.fn().mockResolvedValue({ data: { payload: [] } }) },
}));
vi.mock('dashboard/api/agents', () => ({
  default: { get: vi.fn().mockResolvedValue({ data: [] }) },
}));
vi.mock('dashboard/api/jrcCustomers', () => ({
  default: { contacts: vi.fn(), contact: vi.fn(), saveContact: vi.fn() },
}));

let wrappers;
let route;
const key = form => draftKey(1, 25, form);
const button = (wrapper, text) =>
  wrapper.findAll('button').find(row => row.text().includes(text));
const input = (wrapper, label) =>
  wrapper
    .findAll('label')
    .find(row => row.text().startsWith(label))
    .find('input,select,textarea');
const page = async (component, full = false, props = {}) => {
  const store = createStore({
    getters: {
      getCurrentRole: () => 'agent',
      getCurrentUser: () => ({ id: 25, accounts: [{ id: 1, role: 'agent' }] }),
      'accounts/isFeatureEnabledonAccount': () => () => true,
      'jrcCrm/deals/allDeals': () => [],
      'jrcCrm/proposals/allProposals': () => [],
    },
  });
  store.dispatch = vi.fn().mockResolvedValue();
  store.commit = vi.fn();
  const wrapper = (full ? mount : shallowMount)(component, {
    props,
    global: {
      plugins: [store],
      stubs: {
        Teleport: true,
        RouterLink: true,
        CrmListingHeader: false,
        CrmPageHeader: {
          template: '<header><slot /><slot name="actions" /></header>',
        },
      },
    },
  });
  wrappers.push(wrapper);
  await flushPromises();
  return wrapper;
};
beforeEach(() => {
  HTMLDialogElement.prototype.showModal = vi.fn(function showModal() {
    this.open = true;
  });
  HTMLDialogElement.prototype.close = vi.fn(function closeDialog() {
    this.open = false;
  });
  wrappers = [];
  route = { name: 'crm_deals', query: {}, params: { accountId: '1' } };
  useRoute.mockReturnValue(route);
  useRouter.mockReturnValue({ push: vi.fn(), replace: vi.fn() });
  sessionStorage.clear();
  ContactsAPI.get.mockResolvedValue({ data: { payload: [] } });
  AgentsAPI.get.mockResolvedValue({ data: [] });
  pipelinesAPI.list.mockResolvedValue({ data: [{ id: 10, name: 'Vendas' }] });
  stagesAPI.list.mockResolvedValue({
    data: [{ id: 11, name: 'Qualificação' }],
  });
  productsAPI.list.mockResolvedValue({
    data: [
      {
        id: 12,
        name: 'JRC',
        billing_model: 'one_time',
        unit_price_cents: 10_000,
      },
    ],
  });
  dealsAPI.list.mockResolvedValue({ data: [] });
  dealsAPI.create.mockResolvedValue({ data: { id: 20 } });
  proposalsAPI.creationOptions.mockResolvedValue({
    data: { business_units: [] },
  });
});
afterEach(() => {
  wrappers.forEach(wrapper => wrapper.unmount());
  vi.clearAllMocks();
});

it('DRAFT-01 restores all deal fields and selected products after closing with X', async () => {
  const wrapper = await page(DealsIndex);
  await button(wrapper, 'New deal').trigger('click');
  await flushPromises();
  await input(wrapper, 'Título do negócio').setValue('Nexora completo');
  await input(wrapper, 'Observações').setValue('Notas que devem permanecer');
  await input(wrapper, 'Probabilidade').setValue(70);
  wrapper
    .findComponent({ name: 'CompanyPicker' })
    .vm.$emit('update:modelValue', 33);
  wrapper
    .findComponent({ name: 'ContactPicker' })
    .vm.$emit('update:modelValue', 44);
  await wrapper.get('#deal-tab-products').trigger('click');
  const productSelect = wrapper
    .findAll('select')
    .find(row => row.text().includes('Selecionar produto'));
  await productSelect.setValue(12);
  await button(wrapper, '+ Adicionar').trigger('click');
  await wrapper.get('button[aria-label="Fechar"]').trigger('click');
  expect(readDraft(key('crm:new_deal')).items).toHaveLength(1);
  await button(wrapper, 'New deal').trigger('click');
  await flushPromises();
  expect(input(wrapper, 'Título do negócio').element.value).toBe(
    'Nexora completo'
  );
  expect(input(wrapper, 'Observações').element.value).toBe(
    'Notas que devem permanecer'
  );
  expect(input(wrapper, 'Probabilidade').element.value).toBe('70');
  expect(
    wrapper.findComponent({ name: 'ContactPicker' }).props('modelValue')
  ).toBe(44);
  expect(wrapper.text()).toContain('JRC');
});

it('DRAFT-02 clears only after a successful atomic save and preserves on an API failure', async () => {
  const wrapper = await page(DealsIndex);
  await button(wrapper, 'New deal').trigger('click');
  await flushPromises();
  await input(wrapper, 'Título do negócio').setValue('Não perder');
  dealsAPI.create.mockRejectedValueOnce({
    response: { data: { errors: ['Falha'] } },
  });
  await wrapper.get('#deal-tab-next-action').trigger('click');
  await wrapper.get('form').trigger('submit');
  await flushPromises();
  await wrapper.get('button[aria-label="Fechar"]').trigger('click');
  expect(readDraft(key('crm:new_deal')).form.title).toBe('Não perder');
  await button(wrapper, 'New deal').trigger('click');
  await flushPromises();
  await wrapper.get('#deal-tab-next-action').trigger('click');
  await wrapper.get('form').trigger('submit');
  await flushPromises();
  expect(dealsAPI.create).toHaveBeenLastCalledWith(
    expect.objectContaining({
      deal: expect.objectContaining({ title: 'Não perder' }),
      items: [],
    })
  );
  expect(readDraft(key('crm:new_deal'))).toBeNull();
});

it('DRAFT-03 discards explicitly while ESC preserves the current draft', async () => {
  const wrapper = await page(DealsIndex);
  await button(wrapper, 'New deal').trigger('click');
  await flushPromises();
  await input(wrapper, 'Título do negócio').setValue('Rascunho ESC');
  await wrapper.get('form').trigger('keydown', { key: 'Escape' });
  await button(wrapper, 'New deal').trigger('click');
  await flushPromises();
  expect(input(wrapper, 'Título do negócio').element.value).toBe(
    'Rascunho ESC'
  );
  await button(wrapper, 'Descartar rascunho').trigger('click');
  expect(readDraft(key('crm:new_deal'))).toBeNull();
  expect(input(wrapper, 'Título do negócio').element.value).toBe('');
});

it('DEAL-04 selects an inline native contact while keeping all parent deal fields', async () => {
  const wrapper = await page(DealsIndex);
  await button(wrapper, 'New deal').trigger('click');
  await flushPromises();
  await input(wrapper, 'Título do negócio').setValue('Negócio já preenchido');
  await input(wrapper, 'Observações').setValue('Escopo');
  await button(wrapper, 'Novo contato').trigger('click');
  wrapper
    .findComponent({ name: 'ContactCreateModal' })
    .vm.$emit('created', { id: 81, name: 'Comprador' });
  await flushPromises();
  expect(
    wrapper.findComponent({ name: 'ContactPicker' }).props('modelValue')
  ).toBe(81);
  expect(input(wrapper, 'Título do negócio').element.value).toBe(
    'Negócio já preenchido'
  );
  expect(input(wrapper, 'Observações').element.value).toBe('Escopo');
  expect(wrapper.findComponent({ name: 'ContactCreateModal' }).exists()).toBe(
    false
  );
});

it('DRAFT-04 restores direct proposal identity, commercial conditions and discounted items', async () => {
  const wrapper = await page(ProposalsIndex);
  await button(wrapper, 'Nova proposta').trigger('click');
  await flushPromises();
  await wrapper.get('input[value="customer"]').setValue();
  wrapper
    .findComponent({ name: 'CompanyPicker' })
    .vm.$emit('update:modelValue', 33);
  wrapper
    .findComponent({ name: 'ContactPicker' })
    .vm.$emit('update:modelValue', 44);
  await input(wrapper, 'Título').setValue('Proposta recuperável');
  await wrapper.get('#new-proposal-items select').setValue(12);
  await wrapper.get('[name="proposal-item-quantity"]').setValue(2);
  await input(wrapper, 'Desconto do item').setValue(5);
  await button(wrapper, 'Adicionar item').trigger('click');
  await wrapper
    .get('[name="proposal-payment-condition"]')
    .setValue('installments');
  await wrapper.get('[name="proposal-installments-count"]').setValue(4);
  await input(wrapper, 'Observações').setValue('Condição acordada');
  await wrapper.get('button[aria-label="Fechar"]').trigger('click');
  const draft = readDraft(key('crm:new_proposal'));
  expect(draft).toMatchObject({
    origin: 'customer',
    company_id: 33,
    contact_id: 44,
    commercial: {
      payment_condition: 'installments',
      installments_count: 4,
      term_months: 12,
      commercial_notes: 'Condição acordada',
    },
  });
  expect(draft.items).toEqual([
    expect.objectContaining({
      product_id: 12,
      quantity: 2,
      unit_price_cents: 10_000,
      discount_cents: 500,
    }),
  ]);
  await button(wrapper, 'Nova proposta').trigger('click');
  await flushPromises();
  expect(wrapper.get('input[value="customer"]').element.checked).toBe(true);
  expect(input(wrapper, 'Título').element.value).toBe('Proposta recuperável');
  expect(wrapper.get('[name="proposal-payment-condition"]').element.value).toBe(
    'installments'
  );
  expect(
    wrapper.get('[name="proposal-installments-count"]').element.value
  ).toBe('4');
  expect(input(wrapper, 'Observações').element.value).toBe('Condição acordada');
  expect(
    wrapper.findComponent({ name: 'CompanyPicker' }).props('modelValue')
  ).toBe(33);
  expect(
    wrapper.findComponent({ name: 'ContactPicker' }).props('modelValue')
  ).toBe(44);
});

it('restores catalog items for a linked deal and opens delivery review without sending the draft', async () => {
  dealsAPI.show.mockResolvedValue({
    data: {
      id: 2,
      title: 'Linked deal',
      deal_products: [
        {
          id: 15,
          product_id: 3,
          product: { name: 'Inherited product' },
          quantity: 1,
          unit_price_cents: 2500,
        },
      ],
    },
  });
  productsAPI.list.mockResolvedValue({
    data: [{ id: 7, name: 'Catalog product', unit_price_cents: 1000 }],
  });
  const proposal = {
    id: 1,
    title: 'Saved proposal',
    items_count: 2,
    items: [],
    status: 'draft',
  };
  proposalsAPI.create.mockResolvedValue({ data: proposal });
  proposalsAPI.show.mockResolvedValue({ data: proposal });
  route.query = { new: '1', dealId: '2' };
  const extraItem = {
    product_id: 7,
    quantity: 1,
    unit_price_cents: 1000,
    discount_cents: 0,
  };
  saveDraft(key('crm:new_proposal:deal:2'), { items: [extraItem] });
  const wrapper = await page(ProposalsIndex);
  expect(dealsAPI.show).toHaveBeenCalledWith('2');
  const items = wrapper.get('#new-proposal-items');
  expect(items.isVisible()).toBe(true);
  expect(items.text()).toContain('Inherited product');
  const select = items.get('[name="proposal-catalog-product"]');
  expect(select.findAll('option').map(option => option.text())).toContain(
    'Catalog product'
  );
  expect(items.get('tbody').findAll('tr')).toHaveLength(2);
  const form = wrapper.get('dialog[aria-labelledby="new-proposal-title"] form');
  await form.trigger('submit', {
    submitter: form.get('[value="review-delivery"]').element,
  });
  await flushPromises();

  expect(proposalsAPI.create).toHaveBeenCalledWith({
    deal_id: 2,
    business_unit_id: null,
    items: [extraItem],
  });
  expect(wrapper.get('#proposal-delivery-heading').exists()).toBe(true);
  expect(proposalsAPI.sendProposal).not.toHaveBeenCalled();
});

it('DEAL-01/02 queries the official paginated master contacts and limits the result height', async () => {
  CustomerAPI.contacts.mockResolvedValue({
    data: { payload: [{ id: 44, name: 'Thiago', company_id: 33 }] },
  });
  const wrapper = await page(ContactPicker, true, { companyId: 33 });
  await wrapper.get('input[type="search"]').setValue('Thiago');
  await wrapper.get('input').trigger('keydown', { key: 'Enter' });
  await flushPromises();
  expect(CustomerAPI.contacts).toHaveBeenLastCalledWith({
    q: 'Thiago',
    company_id: 33,
    per_page: 15,
  });
  expect(wrapper.get('.max-h-48').classes()).toContain('overflow-y-auto');
  await button(wrapper, 'Thiago').trigger('click');
  expect(wrapper.emitted('update:modelValue')[0]).toEqual([44]);
});

it('DEAL-03 submits inline contact to the official master endpoint and returns its identity', async () => {
  CustomerAPI.saveContact.mockResolvedValue({
    data: { payload: { id: 81, name: 'Comprador', company_id: 33 } },
  });
  const wrapper = await page(ContactCreateModal, true, { companyId: 33 });
  await input(wrapper, 'Nome').setValue('Comprador');
  await input(wrapper, 'E-mail').setValue('comprador@example.test');
  await wrapper.get('form').trigger('submit');
  await flushPromises();
  expect(CustomerAPI.saveContact).toHaveBeenCalledWith(
    expect.objectContaining({
      name: 'Comprador',
      email: 'comprador@example.test',
      company_id: 33,
    })
  );
  expect(wrapper.emitted('created')[0][0].id).toBe(81);
  expect(readDraft(key('crm:new_contact:33'))).toBeNull();
});

it('uses the current page for global creation and opens the newly created deal after saving', async () => {
  route.name = 'jrc_cockpit';
  route.query = { dealId: '999', page: '3', search: 'preservar' };
  const wrapper = await page(DealsIndex, false, { creationOnly: true });
  expect(wrapper.find('form[role="dialog"]').exists()).toBe(true);
  expect(wrapper.find('table').exists()).toBe(false);
  expect(input(wrapper, 'Título do negócio').element.value).toBe('');
  expect(useRouter().push).not.toHaveBeenCalled();
  await input(wrapper, 'Título do negócio').setValue(
    'Oportunidade no contexto atual'
  );
  await wrapper.get('#deal-tab-next-action').trigger('click');
  await wrapper.get('form').trigger('submit');
  await flushPromises();
  expect(dealsAPI.create).toHaveBeenCalledWith(
    expect.objectContaining({
      deal: expect.objectContaining({
        title: 'Oportunidade no contexto atual',
        pipeline_id: 10,
        stage_id: 11,
      }),
    })
  );
  expect(useRouter().push).toHaveBeenCalledWith({
    name: 'crm_deals',
    params: { accountId: '1' },
    query: { dealId: 20 },
  });
  expect(useRouter().replace).not.toHaveBeenCalled();
  expect(route.query).toEqual({
    dealId: '999',
    page: '3',
    search: 'preservar',
  });
  expect(wrapper.emitted('close')).toHaveLength(1);
});

describe('ContactPicker access withdrawal', () => {
  const selectedContact = {
    id: 44,
    name: 'Cliente selecionado',
    company_id: 33,
  };
  const resultContact = { id: 45, name: 'Cliente da pesquisa', company_id: 33 };
  const failure = status => ({
    response: { status, data: { error: 'Consulta recusada' } },
  });
  const deferred = () => {
    let resolve;
    let reject;
    const promise = new Promise((resolvePromise, rejectPromise) => {
      resolve = resolvePromise;
      reject = rejectPromise;
    });
    return { promise, resolve, reject };
  };

  beforeEach(() => {
    CustomerAPI.contact.mockResolvedValue({
      data: { payload: selectedContact },
    });
    CustomerAPI.contacts.mockResolvedValue({ data: { payload: [] } });
  });

  it.each([401, 403, 404])(
    'removes private names after search status %s without clearing the applied contact',
    async status => {
      CustomerAPI.contacts.mockResolvedValueOnce({
        data: { payload: [resultContact] },
      });
      const wrapper = await page(ContactPicker, true, { modelValue: 44 });
      await wrapper.get('input').trigger('focus');
      await flushPromises();
      expect(wrapper.text()).toContain(selectedContact.name);
      expect(wrapper.text()).toContain(resultContact.name);

      CustomerAPI.contacts.mockRejectedValueOnce(failure(status));
      await wrapper.get('input').trigger('keydown', { key: 'Enter' });
      await flushPromises();

      expect(wrapper.text()).not.toContain(selectedContact.name);
      expect(wrapper.text()).not.toContain(resultContact.name);
      expect(wrapper.get('[role="alert"]').text()).toBe('Consulta recusada');
      expect(wrapper.find('[role="status"]').exists()).toBe(false);
      expect(wrapper.props('modelValue')).toBe(44);
      expect(wrapper.emitted('update:modelValue')).toBeUndefined();
      expect(wrapper.emitted('selected')).toBeUndefined();
    }
  );

  it('discards a pending selected contact after the search loses access', async () => {
    const pendingContact = deferred();
    CustomerAPI.contact.mockReturnValueOnce(pendingContact.promise);
    CustomerAPI.contacts.mockRejectedValueOnce(failure(403));
    const wrapper = await page(ContactPicker, true, { modelValue: 44 });

    await wrapper.get('input').trigger('focus');
    await flushPromises();
    pendingContact.resolve({ data: { payload: selectedContact } });
    await flushPromises();

    expect(wrapper.text()).not.toContain(selectedContact.name);
    expect(wrapper.get('[role="alert"]').text()).toBe('Consulta recusada');
    expect(wrapper.props('modelValue')).toBe(44);
    expect(wrapper.emitted('update:modelValue')).toBeUndefined();
    expect(wrapper.emitted('selected')).toBeUndefined();
  });

  it.each([401, 403, 404])(
    'discards current and late search results after contact resolution status %s',
    async status => {
      const pendingContact = deferred();
      const pendingSearch = deferred();
      CustomerAPI.contact.mockReturnValueOnce(pendingContact.promise);
      CustomerAPI.contacts
        .mockResolvedValueOnce({ data: { payload: [resultContact] } })
        .mockReturnValueOnce(pendingSearch.promise);
      const wrapper = await page(ContactPicker, true, { modelValue: 44 });
      await wrapper.get('input').trigger('focus');
      await flushPromises();
      expect(wrapper.text()).toContain(resultContact.name);
      await wrapper.get('input').trigger('keydown', { key: 'Enter' });

      pendingContact.reject(failure(status));
      await flushPromises();
      expect(wrapper.text()).not.toContain(resultContact.name);
      expect(wrapper.find('[role="status"]').exists()).toBe(false);
      pendingSearch.resolve({ data: { payload: [resultContact] } });
      await flushPromises();

      expect(wrapper.text()).not.toContain(resultContact.name);
      expect(wrapper.get('[role="alert"]').text()).toBe('Consulta recusada');
      expect(wrapper.props('modelValue')).toBe(44);
      expect(wrapper.emitted('update:modelValue')).toBeUndefined();
      expect(wrapper.emitted('selected')).toBeUndefined();
    }
  );

  it('ignores an older denied search after a newer search was authorized', async () => {
    const pendingSearch = deferred();
    CustomerAPI.contacts
      .mockReturnValueOnce(pendingSearch.promise)
      .mockResolvedValueOnce({ data: { payload: [resultContact] } });
    const wrapper = await page(ContactPicker, true, { modelValue: 44 });
    await wrapper.get('input').trigger('focus');
    await wrapper.get('input').trigger('keydown', { key: 'Enter' });
    await flushPromises();
    pendingSearch.reject(failure(403));
    await flushPromises();

    expect(wrapper.text()).toContain(selectedContact.name);
    expect(wrapper.text()).toContain(resultContact.name);
    expect(wrapper.find('[role="alert"]').exists()).toBe(false);
    expect(wrapper.emitted('update:modelValue')).toBeUndefined();
    expect(wrapper.emitted('selected')).toBeUndefined();
  });

  it('preserves the selected contact and existing results on a transient search failure', async () => {
    CustomerAPI.contacts.mockResolvedValueOnce({
      data: { payload: [resultContact] },
    });
    const wrapper = await page(ContactPicker, true, { modelValue: 44 });
    await wrapper.get('input').trigger('focus');
    await flushPromises();
    CustomerAPI.contacts.mockRejectedValueOnce(failure(500));
    await wrapper.get('input').trigger('keydown', { key: 'Enter' });
    await flushPromises();

    expect(wrapper.text()).toContain(selectedContact.name);
    expect(wrapper.text()).toContain(resultContact.name);
    expect(wrapper.get('[role="alert"]').text()).toBe('Consulta recusada');
    expect(wrapper.find('[role="status"]').exists()).toBe(false);
    expect(wrapper.props('modelValue')).toBe(44);
    expect(wrapper.emitted('update:modelValue')).toBeUndefined();
    expect(wrapper.emitted('selected')).toBeUndefined();
  });

  it('keeps an authorized pending search after a transient contact resolution failure', async () => {
    const pendingContact = deferred();
    const pendingSearch = deferred();
    CustomerAPI.contact.mockReturnValueOnce(pendingContact.promise);
    CustomerAPI.contacts.mockReturnValueOnce(pendingSearch.promise);
    const wrapper = await page(ContactPicker, true, { modelValue: 44 });
    await wrapper.get('input').trigger('focus');
    pendingContact.reject(failure(500));
    await flushPromises();
    pendingSearch.resolve({ data: { payload: [resultContact] } });
    await flushPromises();

    expect(wrapper.text()).toContain(resultContact.name);
    expect(wrapper.props('modelValue')).toBe(44);
    expect(wrapper.emitted('update:modelValue')).toBeUndefined();
    expect(wrapper.emitted('selected')).toBeUndefined();
  });

  it('cancels scheduled searches after access is refused', async () => {
    vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout'] });
    try {
      CustomerAPI.contacts.mockRejectedValueOnce(failure(403));
      const wrapper = await page(ContactPicker, true, { modelValue: 44 });
      await wrapper.get('input').setValue('Cliente');
      await wrapper.get('input').trigger('keydown', { key: 'Enter' });
      await flushPromises();
      await vi.advanceTimersByTimeAsync(300);

      expect(CustomerAPI.contacts).toHaveBeenCalledTimes(1);
      expect(wrapper.get('[role="alert"]').text()).toBe('Consulta recusada');
      expect(wrapper.props('modelValue')).toBe(44);
      expect(wrapper.emitted('update:modelValue')).toBeUndefined();
      expect(wrapper.emitted('selected')).toBeUndefined();
    } finally {
      vi.useRealTimers();
    }
  });
});
