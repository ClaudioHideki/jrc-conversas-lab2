import { mount, flushPromises } from '@vue/test-utils';
import { leadsAPI } from 'dashboard/api/crm';
import CustomersAPI from 'dashboard/api/jrcCustomers';
import leadFieldsAPI from 'dashboard/api/crm/leadFields';
import messages from 'dashboard/i18n/locale/en/crm.json';
import LeadCreateModal from '../LeadCreateModal.vue';
import { createStore } from 'vuex';
import { routeLocationKey } from 'vue-router';

vi.mock('dashboard/api/crm', () => ({ leadsAPI: { create: vi.fn() } }));
vi.mock('dashboard/api/crm/products', () => ({
  default: { list: async () => ({ data: [] }) },
}));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
vi.mock('dashboard/api/crm/leadFields', () => ({
  default: { get: vi.fn(async () => ({ data: { fields: [] } })) },
}));
vi.mock('dashboard/api/jrcCustomers', () => ({
  default: { contact: vi.fn(), contacts: vi.fn() },
}));

const mountForm = (props, customerMaster = false) =>
  mount(LeadCreateModal, {
    props,
    global: {
      plugins: [
        createStore({
          getters: {
            'accounts/isFeatureEnabledonAccount': () => () => customerMaster,
            getCurrentUser: () => ({
              accounts: [{ id: 1, role: 'administrator' }],
            }),
          },
        }),
      ],
      provide: { [routeLocationKey]: { params: { accountId: '1' } } },
      stubs: {
        Teleport: true,
        ContactCreateModal: true,
        CompanyEditorDialog: true,
        CompanyPicker: {
          emits: ['selected'],
          template: `<div>
            <button type="button" data-company="42" @click="$emit('selected', { id: 42, name: 'Empresa Teste' })">Empresa Teste</button>
            <button type="button" data-company="43" @click="$emit('selected', { id: 43, name: 'Outra empresa' })">Outra empresa</button>
          </div>`,
        },
      },
    },
  });

describe('Shared lead creation form', () => {
  it('includes configured account fields in the existing qualification payload', async () => {
    leadFieldsAPI.get.mockResolvedValueOnce({
      data: { fields: ['Região', 'Turno'] },
    });
    leadsAPI.create.mockResolvedValue({ status: 201, data: { id: 51 } });
    const wrapper = mountForm();
    await flushPromises();
    expect(leadFieldsAPI.get).toHaveBeenLastCalledWith('1');
    await wrapper.get('[name="name"]').setValue('Pessoa Teste');
    await wrapper.get('[name="email"]').setValue('pessoa@example.test');
    await wrapper
      .findAll('label')
      .find(label => label.text() === 'Região')
      .get('input')
      .setValue('Sudeste');
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(leadsAPI.create).toHaveBeenLastCalledWith({
      lead: expect.objectContaining({
        qualification: { fields: [{ label: 'Região', value: 'Sudeste' }] },
      }),
    });
    wrapper.unmount();
  });

  it('prefills the selected Contact and posts the same contact ID', async () => {
    leadsAPI.create.mockResolvedValue({
      status: 201,
      data: { id: 22, contact_id: 141 },
    });
    const wrapper = mountForm({
      contact: {
        id: 141,
        name: 'Thiago',
        email: 'thiago@example.test',
        phoneNumber: '+5511988887777',
        additionalAttributes: { companyName: 'GoPure' },
      },
    });
    expect(wrapper.get('[name="name"]').element.value).toBe('Thiago');
    expect(wrapper.get('[name="company_name"]').element.value).toBe('GoPure');
    expect(wrapper.get('[name="phone"]').element.value).toBe('+5511988887777');
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(leadsAPI.create).toHaveBeenCalledWith({
      lead: expect.objectContaining({
        contact_id: 141,
        name: 'Thiago',
        email: 'thiago@example.test',
      }),
    });
    expect(wrapper.emitted('created')[0][0].contact_id).toBe(141);
  });

  it('selects the newly created company and contact without losing lead notes', async () => {
    CustomersAPI.contacts.mockResolvedValue({ data: { payload: [] } });
    const person = {
      id: 94,
      name: 'Pessoa Teste',
      email: 'pessoa@example.test',
      company_id: 91,
    };
    CustomersAPI.contact.mockResolvedValue({ data: { payload: person } });
    leadsAPI.create.mockResolvedValue({ status: 201, data: { id: 27 } });

    const wrapper = mountForm(undefined, true);
    await wrapper.get('[name="notes"]').setValue('Rascunho em andamento');
    await wrapper
      .findAll('button')
      .find(row => row.text() === messages.CRM.CREATION.NEW_COMPANY)
      .trigger('click');
    wrapper.getComponent({ name: 'CompanyEditorDialog' }).vm.$emit('saved', {
      id: 91,
      name: 'Empresa nova',
    });
    await flushPromises();

    await wrapper
      .findAll('button')
      .find(row => row.text() === messages.CRM.CREATION.NEW_CONTACT)
      .trigger('click');
    const editor = wrapper.getComponent({ name: 'ContactCreateModal' });
    expect(editor.props('companyId')).toBe(91);
    editor.vm.$emit('created', person);
    await flushPromises();

    expect(wrapper.get('[name="name"]').element.value).toBe(person.name);
    expect(wrapper.get('[name="email"]').element.value).toBe(person.email);
    expect(wrapper.get('[name="notes"]').element.value).toBe(
      'Rascunho em andamento'
    );
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(leadsAPI.create).toHaveBeenLastCalledWith({
      lead: expect.objectContaining({
        company_id: 91,
        company_name: 'Empresa nova',
        contact_id: 94,
      }),
    });
    wrapper.unmount();
  });

  it('uses the same endpoint for manual creation without inventing a contact ID', async () => {
    leadsAPI.create.mockResolvedValue({
      status: 201,
      data: { id: 23, contact_id: 142 },
    });
    const wrapper = mountForm();
    await wrapper.get('[name="name"]').setValue('Pessoa nova');
    await wrapper.get('[name="email"]').setValue('nova@example.test');
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(leadsAPI.create.mock.calls[0][0].lead).not.toHaveProperty(
      'contact_id'
    );
    expect(wrapper.emitted('created')[0][0].contact_id).toBe(142);
  });

  it('preserves input and displays safe feedback on an API failure', async () => {
    leadsAPI.create.mockRejectedValue({
      response: { status: 500, data: { errors: ['internal stack trace'] } },
    });
    const wrapper = mountForm();
    await wrapper.get('[name="name"]').setValue('Não perder');
    await wrapper.get('[name="email"]').setValue('valido@example.test');
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(wrapper.get('[role="alert"]').text()).toBe(
      messages.CRM.LEAD_FORM.ERROR
    );
    expect(wrapper.text()).not.toContain('internal stack trace');
    expect(wrapper.get('[name="name"]').element.value).toBe('Não perder');
    expect(wrapper.emitted('created')).toBeUndefined();
    expect(wrapper.get('[type="submit"]').element.disabled).toBe(false);
  });

  it('prevents double submission while a save is pending', async () => {
    let resolve;
    leadsAPI.create.mockImplementation(
      () =>
        new Promise(done => {
          resolve = done;
        })
    );
    const wrapper = mountForm();
    await wrapper.get('[name="name"]').setValue('Pessoa nova');
    await wrapper.get('[name="email"]').setValue('valido@example.test');
    await wrapper.get('form').trigger('submit');
    await wrapper.get('form').trigger('submit');
    expect(leadsAPI.create).toHaveBeenCalledTimes(1);
    resolve({ status: 201, data: { id: 24, contact_id: 143 } });
    await flushPromises();
  });

  it('lists people from the selected company and sends only the chosen identity', async () => {
    const person = {
      id: 88,
      name: 'Operadora Teste',
      email: 'pessoa@example.test',
      phone_number: '+551199887766',
      company_id: 42,
    };
    CustomersAPI.contacts.mockResolvedValue({ data: { payload: [person] } });
    CustomersAPI.contact.mockResolvedValue({ data: { payload: person } });
    leadsAPI.create.mockResolvedValue({ status: 201, data: { id: 92 } });
    const wrapper = mountForm(undefined, true);
    await wrapper.get('button[data-company="42"]').trigger('click');
    await flushPromises();
    expect(CustomersAPI.contacts).toHaveBeenCalledWith(
      expect.objectContaining({ company_id: 42, page: 1 }),
      { accountId: 1 }
    );
    const result = wrapper
      .findAll('button')
      .find(button => button.text().includes(person.name));
    await result.trigger('click');
    await flushPromises();
    expect(wrapper.get('[name="name"]').element.value).toBe(person.name);
    expect(wrapper.get('[name="email"]').element.value).toBe(person.email);
    expect(wrapper.get('[name="phone"]').element.value).toBe(
      person.phone_number
    );
    expect(wrapper.get('[name="email"]').element.readOnly).toBe(true);
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(leadsAPI.create).toHaveBeenCalledWith({
      lead: expect.objectContaining({
        contact_id: person.id,
        company_id: 42,
        company_name: 'Empresa Teste',
        email: person.email,
      }),
    });
    wrapper.unmount();
  });

  it('discards an old search when the company changes and keeps the form open on an outside release', async () => {
    sessionStorage.clear();
    CustomersAPI.contacts.mockClear();
    const pendingSearches = [];
    CustomersAPI.contacts.mockImplementation(({ company_id: companyId }) =>
      companyId === 42
        ? new Promise(resolve => {
            pendingSearches.push(resolve);
          })
        : Promise.resolve({ data: { payload: [] } })
    );
    const wrapper = mountForm(undefined, true);
    const switchCompany = async id => {
      await wrapper.get(`button[data-company="${id}"]`).trigger('click');
      await flushPromises();
      expect(
        wrapper.getComponent({ name: 'ContactPicker' }).props('companyId')
      ).toBe(id);
    };
    await switchCompany(42);
    await switchCompany(43);
    const companyScopes = CustomersAPI.contacts.mock.calls.map(
      ([params]) => params.company_id
    );
    expect([...new Set(companyScopes)]).toEqual([42, 43]);
    expect(companyScopes.at(-1)).toBe(43);
    pendingSearches.forEach(resolve =>
      resolve({
        data: { payload: [{ id: 88, name: 'Pessoa da empresa anterior' }] },
      })
    );
    await flushPromises();
    expect(wrapper.text()).not.toContain('Pessoa da empresa anterior');
    await wrapper.get('[name="name"]').setValue('Nome para copiar');
    await wrapper.get('[name="name"]').trigger('pointerdown');
    const backdrop = wrapper.get('form').element.parentElement;
    backdrop.dispatchEvent(new MouseEvent('click', { bubbles: true }));
    expect(wrapper.emitted('close')).toBeUndefined();
    expect(wrapper.get('[name="name"]').element.value).toBe('Nome para copiar');
    await wrapper.get('form').trigger('keydown', { key: 'Escape' });
    expect(wrapper.emitted('close')).toHaveLength(1);
    wrapper.unmount();
  });
});
