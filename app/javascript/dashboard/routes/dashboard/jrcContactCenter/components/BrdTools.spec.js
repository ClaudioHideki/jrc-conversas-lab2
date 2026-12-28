import { mount } from '@vue/test-utils';
import { describe, expect, it } from 'vitest';
import BrdTrunks from './BrdTrunks.vue';
import BrdMenuMap from './BrdMenuMap.vue';
import PabxPublicationFields from './PabxPublicationFields.vue';

describe('Scoped bRd tools', () => {
  it('only lists imported numbers attached to an authorized trunk', async () => {
    const view = mount(BrdTrunks, {
      props: {
        trunks: [4, 5],
        sources: [
          { name: '1001', trunk: '4', secret: 'discard-me' },
          { name: '1002', trunk: '9' },
          { name: '1003', trunk: '5' },
        ],
      },
    });
    expect(view.text()).toContain('1001');
    expect(view.text()).not.toContain('1002');
    expect(view.text()).not.toContain('discard-me');
    await view.get('input').setValue('1003');
    expect(view.findAll('article')).toHaveLength(1);
    expect(view.text()).toContain('1003');
    await view.setProps({ trunks: [] });
    expect(view.text()).not.toContain('1003');
  });

  it('marks duplicate keys and unresolved routes and allows focusing each exit', async () => {
    const draft = {
      routes: [
        { key: '1', type: 'hangup' },
        { key: '1', type: 'queues', target: 77 },
      ],
    };
    const view = mount(BrdMenuMap, {
      props: { draft, choices: { queues: [] } },
    });
    expect(view.text().match(/Confira a tecla/g)).toHaveLength(2);
    await view.get('[data-map-focus="1"]').trigger('click');
    expect(view.emitted('focus')[0]).toEqual([1]);
  });

  it('binds hangup and unconfirmed destinations without guessing a target', async () => {
    const choices = {
      ivr: [
        {
          id: 3,
          external_id: '8',
          name: 'Entrada',
          options: [
            { key: '0', redirect: 'F' },
            { key: '1', redirect: 'Q', id: '7', unconfirmed: true },
          ],
        },
      ],
      queues: [{ id: 8, external_id: '7', name: 'Comercial' }],
      audio: [],
      extensions: [],
    };
    const view = mount(PabxPublicationFields, {
      props: { choices, resource: 'ivr', modelValue: {} },
    });
    await view.get('[data-source]').setValue('3');
    const preview = view.get('[data-brd-menu-map]');
    expect(preview.text()).toContain('Encerrar chamada');
    expect(preview.text()).toContain('Destino indisponível');
    expect(preview.text()).not.toContain('Comercial');
  });
});
