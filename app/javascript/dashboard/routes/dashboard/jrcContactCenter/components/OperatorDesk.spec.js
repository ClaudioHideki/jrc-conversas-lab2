import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import { createI18n } from 'vue-i18n';
import messages from 'dashboard/i18n/locale/en/jrcContactCenter.json';
import API from 'dashboard/api/jrcContactCenter';
import OperatorDesk from './OperatorDesk.vue';

vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: {
    brdOperations: vi.fn(),
    runBrdOperation: vi.fn(),
    connectOperator: vi.fn(),
    disconnectOperator: vi.fn(),
  },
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

describe('JRC Operadora individual', () => {
  const personal = [{ ...units[0], individual: true }];
  const handle = 'a'.repeat(64);
  const connected = {
    unit_id: 2,
    expires_in: 300,
    operator_session: handle,
  };
  beforeEach(() => {
    API.connectOperator.mockResolvedValue(reply(connected));
    API.brdOperations.mockResolvedValue(
      reply({ units: personal, unit_id: 2, actions: [list] })
    );
  });
  afterEach(() => vi.useRealTimers());

  async function connect(wrapper, code = '000721') {
    await wrapper.get('[name=password]').setValue('synthetic-pass');
    await wrapper.get('[name=two_factor_code]').setValue(code);
    await wrapper.get('[data-operator-login]').trigger('submit');
    await flushPromises();
  }

  it('keeps passwords and codes out of operations and reuses the scoped session', async () => {
    const wrapper = render({ units: personal });
    expect(wrapper.text()).toContain('aplicativo autenticador');
    expect(API.brdOperations).not.toHaveBeenCalled();
    await connect(wrapper, '12');
    expect(API.connectOperator).not.toHaveBeenCalled();
    await connect(wrapper);
    expect(API.connectOperator).toHaveBeenCalledWith(
      1,
      { unit_id: 2, password: 'synthetic-pass', two_factor_code: '000721' },
      expect.anything()
    );
    expect(wrapper.text()).toContain('Sessão individual ativa');
    expect(wrapper.find('[data-create-did]').exists()).toBe(false);
    await wrapper.get('[data-operator-action=A054]').trigger('click');
    expect(wrapper.find('input[type=password]').exists()).toBe(false);
    API.runBrdOperation.mockResolvedValue(
      reply({ state: 'observed', rows: [] })
    );
    const checkRead = async i => {
      await wrapper.get('form').trigger('submit');
      await flushPromises();
      expect(API.runBrdOperation.mock.calls[i][1]).toEqual({
        unit_id: 2,
        operation: 'A054',
        brd_input: { id: '720' },
        operator_session: handle,
      });
    };
    await checkRead(0);
    await checkRead(1);
    expect(API.connectOperator).toHaveBeenCalledTimes(1);
    expect(wrapper.html()).not.toContain(handle);
    await wrapper.get('[data-disconnect]').trigger('click');
    expect(API.disconnectOperator).toHaveBeenCalledWith(1, 2, handle);
    expect(wrapper.find('[data-operator-login]').exists()).toBe(true);
  });

  it('clears credentials on failure without displaying upstream messages', async () => {
    API.connectOperator.mockRejectedValueOnce({
      response: {
        data: { error: 'INVALID_REQUEST', message: 'synthetic-pass' },
      },
    });
    const wrapper = render({ units: personal });
    await connect(wrapper);
    expect(wrapper.text()).toContain('Confira sua senha');
    expect(wrapper.text()).not.toContain('synthetic-pass');
    expect(wrapper.get('[name=password]').element.value).toBe('');
    expect(wrapper.get('[name=two_factor_code]').element.value).toBe('');
    expect(API.brdOperations).not.toHaveBeenCalled();
  });

  it('drops the session when the provider refuses access without replaying the operation', async () => {
    const wrapper = render({ units: personal });
    await connect(wrapper);
    API.runBrdOperation.mockRejectedValueOnce({
      response: { status: 422, data: { error: 'OPERATOR_SESSION_EXPIRED' } },
    });
    await wrapper.get('[data-operator-action=A054]').trigger('click');
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(API.runBrdOperation).toHaveBeenCalledTimes(1);
    expect(wrapper.text()).toContain('Sua sessão terminou');
    expect(wrapper.find('[data-operator-login]').exists()).toBe(true);
  });

  it('ends the session automatically and clears the menu after five minutes', async () => {
    vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout', 'Date'] });
    const wrapper = render({ units: personal });
    await connect(wrapper);
    await vi.advanceTimersByTimeAsync(300000);
    expect(API.disconnectOperator).toHaveBeenCalledWith(1, 2, handle);
    expect(wrapper.find('[data-operator-action]').exists()).toBe(false);
    expect(wrapper.text()).toContain('Sua sessão terminou');
  });

  it('explains an unconfirmed second factor and withholds the menu', async () => {
    API.connectOperator.mockRejectedValueOnce({
      response: { data: { error: 'OPERATOR_MFA_UNVERIFIED' } },
    });
    const wrapper = render({ units: personal });
    await connect(wrapper);
    expect(wrapper.text()).toContain('não confirmou que o segundo fator');
    expect(API.brdOperations).not.toHaveBeenCalled();
  });

  it('rejects a login reply from a different unit', async () => {
    API.connectOperator.mockResolvedValueOnce(
      reply({ ...connected, unit_id: 3 })
    );
    const wrapper = render({ units: personal });
    await connect(wrapper);
    expect(API.brdOperations).not.toHaveBeenCalled();
    expect(wrapper.find('[data-operator-login]').exists()).toBe(true);
  });

  it('disconnects the previous unit before another is used', async () => {
    const wrapper = render({ units: [...personal, { ...personal[0], id: 3 }] });
    await wrapper.get('select').setValue(2);
    await connect(wrapper);
    await wrapper.get('select').setValue(3);
    expect(API.disconnectOperator).toHaveBeenCalledWith(1, 2, handle);
    expect(wrapper.find('[data-operator-login]').exists()).toBe(true);
    expect(wrapper.find('[data-operator-action]').exists()).toBe(false);
  });
});
