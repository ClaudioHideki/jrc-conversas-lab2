import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import { createI18n } from 'vue-i18n';
import messages from 'dashboard/i18n/locale/en/jrcContactCenter.json';
import API from 'dashboard/api/jrcContactCenter';
import OperatorDesk from './OperatorDesk.vue';

vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { brdOperations: vi.fn(), runBrdOperation: vi.fn() },
}));
enableAutoUnmount(afterEach);
const units = [{ id: 2, name: 'Central sintética' }];
const create = {
  area: 'DIDs administrativos',
  title: 'Criar novo DID',
  id: 'A055',
  customer: '720',
  operator: true,
  mode: 'write',
  fields: { alias: 'string', obs: 'string', accountcode: 'integer' },
  required: ['alias', 'obs', 'accountcode'],
};
const list = {
  area: create.area,
  title: 'Listar DIDs de um cliente',
  customer: '720',
  id: 'A054',
  operator: true,
  mode: 'read',
  fields: { id: 'identifier' },
};
const actions = [
  create,
  list,
  {
    id: 'C001',
    area: 'Painel',
    title: 'Cliente',
    mode: 'read',
    operator: false,
  },
  {
    id: 'A022',
    area: 'Clientes',
    title: 'Consultar histórico',
    operator: true,
    mode: 'read',
    fields: {},
  },
];
const reply = values => ({
  data: { account_id: '1', contract_version: 1, ...values },
});
function render(operator = { units }) {
  return mount(OperatorDesk, {
    props: { accountId: 1, context: { operator, capabilities: {}, cards: [] } },
    global: {
      stubs: { RouterLink: true },
      plugins: [
        createI18n({ legacy: false, locale: 'pt', messages: { pt: messages } }),
      ],
    },
  });
}
beforeEach(() => {
  vi.resetAllMocks();
  API.brdOperations.mockResolvedValue(reply({ units, unit_id: 2, actions }));
});
describe('JRC Operadora', () => {
  it('explains missing credentials locally and never asks for a service password', () => {
    const wrapper = render({ units: [], reason: 'IDENTITY' });
    expect(wrapper.text()).toContain('conta de serviço');
    expect(wrapper.find('input').exists()).toBe(false);
    expect(API.brdOperations).not.toHaveBeenCalled();
  });
  it('keeps the delegated menu read-only when only the DID directory is granted', async () => {
    API.brdOperations.mockResolvedValue(
      reply({ units, unit_id: 2, actions: [list] })
    );
    const wrapper = render();
    await flushPromises();
    expect(wrapper.findAll('[data-operator-action]')).toHaveLength(1);
    expect(wrapper.get('[data-operator-action]').text()).toContain(list.title);
    expect(wrapper.find('[data-create-did]').exists()).toBe(false);
    expect(API.runBrdOperation).not.toHaveBeenCalled();
  });
  it('auto-loads only the local operator menu and filters by accent, code and mode', async () => {
    const wrapper = render();
    await flushPromises();
    expect(API.brdOperations).toHaveBeenCalledTimes(1);
    expect(API.runBrdOperation).not.toHaveBeenCalled();
    expect(wrapper.findAll('[data-operator-action]')).toHaveLength(3);
    const search = wrapper.get('input[type=search]');
    await search.setValue('historico');
    expect(
      wrapper.get('[data-operator-action]').attributes('data-operator-action')
    ).toBe('A022');
    await search.setValue('a054');
    expect(wrapper.get('[data-operator-action]').text()).toContain(list.title);
    await wrapper
      .findAll('button')
      .find(b => b.text() === 'Alterações')
      .trigger('click');
    expect(wrapper.findAll('[data-operator-action]')).toHaveLength(0);
  });
  it('fixes the customer on review, discards the code and requires a fresh confirmation after cancel', async () => {
    const wrapper = render();
    const review = { revision: 'revision', nonce: 'synthetic', expires: 123 };
    API.runBrdOperation
      .mockResolvedValueOnce(reply({ state: 'review', ...review }))
      .mockResolvedValueOnce(reply({ state: 'review', ...review }))
      .mockResolvedValueOnce(
        reply({ state: 'confirmed', imported: true, receipt_id: 17 })
      );
    await flushPromises();
    await wrapper.get('[data-create-did]').trigger('click');
    expect(wrapper.get('input[readonly]').element.value).toBe('720');
    await wrapper.get('input[type=password]').setValue('123456');
    const reviewAndClick = async index => {
      const inputs = wrapper.findAll('form input[type=text]');
      await inputs[0].setValue('00002000001');
      await inputs[1].setValue('Atendimento');
      await wrapper.get('form').trigger('submit');
      await flushPromises();
      const body = API.runBrdOperation.mock.calls[index][1];
      expect(body.brd_input.accountcode).toBe('720');
      expect(body.confirmation).toBeUndefined();
      expect(wrapper.get('input[type=password]').element.value).toBe('');
      await wrapper.findAll('form button')[index].trigger('click');
      await flushPromises();
    };
    await reviewAndClick(0);
    await reviewAndClick(1);
    const confirmation = API.runBrdOperation.mock.calls[2][1];
    expect(confirmation.confirmation).toEqual({ ...review, confirm: true });
    expect(confirmation.two_factor_code).toBeUndefined();
    expect(wrapper.text()).toContain('importado para esta unidade');
    await wrapper.get('form input[type=text]').setValue('00002000002');
    expect(wrapper.text()).not.toContain('importado para esta unidade');
  });
  it('limits a read to the mapped customer and clears the form if permission is revoked', async () => {
    API.runBrdOperation.mockRejectedValueOnce({ response: { status: 403 } });
    const wrapper = render();
    await flushPromises();
    await wrapper.get('[data-operator-action=A054]').trigger('click');
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(API.runBrdOperation.mock.calls[0][1].brd_input).toEqual({
      id: '720',
    });
    expect(wrapper.find('form').exists()).toBe(false);
    expect(wrapper.find('[data-create-did]').exists()).toBe(false);
  });
  it('discards a late response from a different unit and hides ungranted operations', async () => {
    const both = [...units, { id: 3, name: 'Outra unidade' }];
    let complete;
    API.brdOperations
      .mockImplementationOnce(
        () =>
          new Promise(resolve => {
            complete = resolve;
          })
      )
      .mockResolvedValueOnce(
        reply({ units: both, unit_id: 3, actions: [list] })
      );
    const wrapper = render({ units: both });
    expect(API.brdOperations).not.toHaveBeenCalled();
    await wrapper.get('select').setValue(2);
    await wrapper.get('select').setValue(3);
    complete(reply({ units: both, unit_id: 2, actions }));
    await flushPromises();
    expect(wrapper.find('[data-create-did]').exists()).toBe(false);
    expect(wrapper.find('[data-operator-action=A054]').exists()).toBe(true);
    expect(wrapper.text()).toContain('permissão de publicação');
    expect(API.brdOperations.mock.calls[0][2].aborted).toBe(true);
  });
});
