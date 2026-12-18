import { mount, flushPromises } from '@vue/test-utils';
import { describe, it, expect, vi } from 'vitest';
import { createI18n } from 'vue-i18n';
import messages from 'dashboard/i18n/locale/en/jrcContactCenter.json';
import API from 'dashboard/api/jrcContactCenter';
import BrdFlowPanel from './BrdFlowPanel.vue';

function render() {
  return mount(BrdFlowPanel, {
    props: { accountId: '7', draftId: '10', revision: 2 },
    global: {
      plugins: [
        createI18n({ legacy: false, locale: 'pt', messages: { pt: messages } }),
      ],
    },
  });
}
const reply = {
  data: {
    revision: 2,
    plan: {
      start: 'entry',
      nodes: [
        {
          id: 'entry',
          type: 'menu',
          routes: [{ digit: '1', target: 'sales' }],
          issues: ['audio_required'],
        },
      ],
    },
    inventory: { status: 'ok', queues: [{ name: 'Comercial', id: '10' }] },
  },
};
describe('Flow bRd', () => {
  it('keeps checks local by default and separates inventory', async () => {
    const request = vi.spyOn(API, 'brdPlan').mockResolvedValue(reply);
    const view = render();
    expect(request).not.toHaveBeenCalled();
    await view.findAll('button')[0].trigger('click');
    await flushPromises();
    expect(request).toHaveBeenCalledWith('7', '10', 2, false);
    expect(view.text()).toContain('1 → sales');
    expect(view.text()).toContain('Selecione um áudio');
    expect(view.text()).not.toContain('Comercial');
    await view.findAll('button')[1].trigger('click');
    await flushPromises();
    expect(request).toHaveBeenCalledWith('7', '10', 2, true);
    expect(view.text()).toContain('Comercial');
    await view.setProps({ revision: 3 });
    expect(view.text()).not.toContain('Comercial');
    request.mockRestore();
  });
  it('discards stale tenant results and revokes access', async () => {
    let resolve;
    const request = vi
      .spyOn(API, 'brdPlan')
      .mockReturnValueOnce(
        new Promise(done => {
          resolve = done;
        })
      )
      .mockRejectedValueOnce({ response: { status: 403 } });
    const view = render();
    await view.findAll('button')[1].trigger('click');
    await view.setProps({ accountId: '8' });
    resolve(reply);
    await flushPromises();
    expect(view.text()).not.toContain('Comercial');
    await view.find('button').trigger('click');
    await flushPromises();
    expect(view.emitted('denied')).toHaveLength(1);
    request.mockRestore();
  });
});
