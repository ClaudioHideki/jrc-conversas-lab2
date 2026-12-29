import { beforeEach, afterEach, describe, expect, it, vi } from 'vitest';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import { createI18n } from 'vue-i18n';
import messages from 'dashboard/i18n/locale/en/jrcContactCenter.json';
import API from 'dashboard/api/jrcContactCenter';
import BrdSuite from './BrdSuite.vue';
import { serialize } from './brdFields';

vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { brdOperations: vi.fn(), runBrdOperation: vi.fn() },
}));
enableAutoUnmount(afterEach);
const response = data => ({
  data: { account_id: '1', contract_version: 1, ...data },
});
const units = [{ id: 2, name: 'Unidade sintética' }];
const actions = [
  { area: 'PINs', title: 'Consultar', id: 'C067', mode: 'read', fields: {} },
  {
    area: 'PINs',
    title: 'Cadastrar',
    id: 'C070',
    mode: 'write',
    fields: { pinDesc: 'string', pinCode: 'private' },
    required: ['pinDesc', 'pinCode'],
  },
  {
    area: 'Troncos',
    title: 'Ver troncos',
    operator: true,
    id: 'A113',
    fields: { id: 'identifier' },
    targets: ['9'],
    mode: 'read',
  },
];
function render() {
  return mount(BrdSuite, {
    props: { accountId: 1, resource: 'pabx' },
    global: {
      plugins: [
        createI18n({ legacy: false, locale: 'pt', messages: { pt: messages } }),
      ],
    },
  });
}
beforeEach(() => {
  vi.resetAllMocks();
  API.brdOperations
    .mockResolvedValueOnce(response({ units }))
    .mockResolvedValueOnce(response({ units, actions, unit_id: 2 }));
});
async function select(wrapper, id) {
  await wrapper.get('button').trigger('click');
  await flushPromises();
  await wrapper.get('select').setValue('2');
  await flushPromises();
  const [, area, action] = wrapper.findAll('select');
  await area.setValue('PINs');
  await action.setValue(id);
}
describe('BrdSuite', () => {
  it('loads on demand and never shows operator actions in the client list', async () => {
    const wrapper = render();
    expect(API.brdOperations).not.toHaveBeenCalled();
    await select(wrapper, 'C067');
    expect(wrapper.text()).not.toContain('Troncos');
    expect(API.runBrdOperation).not.toHaveBeenCalled();
    API.runBrdOperation.mockResolvedValue(
      response({
        state: 'observed',
        rows: Array.from({ length: 21 }, (_, i) => ({
          id: String(i + 1),
          name: 'Item ' + (i + 1),
        })),
      })
    );
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(wrapper.findAll('tbody tr')).toHaveLength(20);
    await wrapper.get('input[type="search"]').setValue('Item 21');
    expect(wrapper.findAll('tbody tr')).toHaveLength(1);
  });
  it('discards an observation arriving after account change', async () => {
    const wrapper = render();
    await select(wrapper, 'C067');
    let resolve;
    API.runBrdOperation.mockImplementation(
      () =>
        new Promise(done => {
          resolve = done;
        })
    );
    await wrapper.get('form').trigger('submit');
    await wrapper.setProps({ accountId: 3 });
    resolve(response({ state: 'observed', rows: [{ name: 'outro escopo' }] }));
    await flushPromises();
    expect(wrapper.text()).not.toContain('outro escopo');
    expect(wrapper.find('form').exists()).toBe(false);
  });
  it('invalidates a review on changes and requires a separate confirmation', async () => {
    const wrapper = render();
    await select(wrapper, 'C070');
    const proof = { revision: 'r', nonce: 'n', expires: 123 };
    API.runBrdOperation.mockResolvedValue(
      response({ state: 'review', ...proof })
    );
    await wrapper.get('input[type="text"]').setValue('Teste');
    await wrapper.get('input[type="password"]').setValue('1234');
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(wrapper.text()).toContain('Confirmar envio');
    expect(wrapper.text()).not.toContain('1234');
    await wrapper.get('input[type="password"]').setValue('5678');
    expect(wrapper.text()).not.toContain('Confirmar envio');
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    API.runBrdOperation.mockResolvedValue(response({ state: 'accepted' }));
    await wrapper.findAll('form button').at(-1).trigger('click');
    await flushPromises();
    expect(API.runBrdOperation.mock.calls.at(-1)[1].confirmation).toEqual({
      ...proof,
      confirm: true,
    });
    expect(wrapper.text()).toContain('Solicitação recebida');
    expect(wrapper.get('input[type="password"]').element.value).toBe('');
  });
  it('omits hidden destinations and rejects repeated rule ids', () => {
    expect(
      serialize(
        { destino: 'string', destino_ura: 'integer', destino_ramal: 'integer' },
        { destino: 'U', destino_ura: '1', destino_ramal: '3' }
      )
    ).toEqual({ destino: 'U', destino_ura: '1' });
    expect(() =>
      serialize({ order: 'object' }, { order: '12=1,12=2' })
    ).toThrow();
  });
});
