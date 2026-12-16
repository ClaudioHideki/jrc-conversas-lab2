import { flushPromises, mount } from '@vue/test-utils';
import { createI18n } from 'vue-i18n';
import { afterEach, describe, expect, it, vi } from 'vitest';
import App from './App.vue';
import messages from './pt_BR.json';

const portal = '/portal/manual-de-cultura';
const allowed = {
  accounts: [
    { id: 1, name: 'GRUPO JRC', administrator: false, employee: true },
  ],
};

function response(status, data = {}) {
  return { ok: status === 200, status, json: async () => data };
}

function render(props = {}) {
  return mount(App, {
    props,
    global: {
      plugins: [
        createI18n({
          legacy: false,
          locale: 'pt_BR',
          messages: { pt_BR: messages },
        }),
      ],
    },
  });
}

afterEach(() => vi.unstubAllGlobals());

describe('Manual de Cultura session entry', () => {
  it('opens the manual with the authorized JRC dashboard session without submitting a password', async () => {
    const fetcher = vi
      .fn()
      .mockResolvedValueOnce(response(200, allowed))
      .mockResolvedValueOnce(response(200, { entries: [] }));
    vi.stubGlobal('fetch', fetcher);

    const wrapper = render();
    await flushPromises();

    expect(fetcher.mock.calls.map(([url]) => url)).toEqual([
      `${portal}/session`,
      `${portal}/api/accounts/1/manuals`,
    ]);
    expect(wrapper.find('input[type="password"]').exists()).toBe(false);
    expect(wrapper.text()).toContain('Minha ciência');
    wrapper.unmount();
  });

  it('explains a permission denial and rechecks access without demanding credentials', async () => {
    const fetcher = vi
      .fn()
      .mockResolvedValueOnce(response(403))
      .mockResolvedValueOnce(response(200, allowed))
      .mockResolvedValueOnce(response(200, { entries: [] }));
    vi.stubGlobal('fetch', fetcher);

    const wrapper = render();
    await flushPromises();
    expect(wrapper.text()).toContain('Você está conectado ao JRC');
    expect(wrapper.find('input[type="password"]').exists()).toBe(false);

    const retry = wrapper
      .findAll('button')
      .find(button => button.text() === 'Tentar novamente');
    await retry.trigger('click');
    await flushPromises();

    expect(fetcher).toHaveBeenCalledTimes(3);
    expect(wrapper.text()).toContain('Minha ciência');
    wrapper.unmount();
  });

  it('denies the separate document publisher route for a reader', async () => {
    const fetcher = vi
      .fn()
      .mockResolvedValueOnce(response(200, allowed))
      .mockResolvedValueOnce(response(200, { entries: [] }));
    vi.stubGlobal('fetch', fetcher);
    const wrapper = render({ accountId: 1, view: 'new' });
    await flushPromises();

    expect(wrapper.text()).toContain('publicação de documentos é reservada');
    expect(wrapper.find('[aria-haspopup="dialog"]').exists()).toBe(false);
    expect(wrapper.find('dialog').exists()).toBe(false);
    expect(fetcher.mock.calls.map(([url]) => url)).toEqual([
      `${portal}/session`,
      `${portal}/api/accounts/1/manuals`,
    ]);
    wrapper.unmount();
  });

  it('does not select another authorized account when the dashboard account has no grant', async () => {
    const fetcher = vi.fn().mockResolvedValue(response(200, allowed));
    vi.stubGlobal('fetch', fetcher);
    const wrapper = render({ accountId: 2, view: 'catalog' });
    await flushPromises();

    expect(wrapper.text()).toContain('Você está conectado ao JRC');
    expect(fetcher).toHaveBeenCalledTimes(1);
    wrapper.unmount();
  });

  it('manages existing versions from materials without showing a second creation tab', async () => {
    const admin = {
      accounts: [{ ...allowed.accounts[0], administrator: true }],
    };
    vi.stubGlobal(
      'fetch',
      vi.fn(async url => {
        if (url.endsWith('/session')) return response(200, admin);
        if (url.endsWith('/manuals')) return response(200, { entries: [] });
        if (url.endsWith('/admin/setup'))
          return response(200, {
            units: [{ id: 'account', name: 'Conta inteira' }],
            versions: [
              {
                id: 2,
                title: 'Guia interno',
                number: 1,
                state: 'draft',
                unit_ids: ['account'],
                files: [],
                manageable: true,
              },
            ],
          });
        return response(200, {
          summary: {
            total: 0,
            confirmed: 0,
            pending: 0,
            percentage: 0,
            distribution: [],
          },
          recent: [],
          rows: [],
        });
      })
    );
    const wrapper = render({ accountId: 1, view: 'administration' });
    await flushPromises();

    const buttons = () => wrapper.findAll('button');
    await buttons()
      .find(button => button.text() === 'Arquivos e materiais')
      .trigger('click');
    expect(wrapper.text()).toContain('Guia interno');
    expect(buttons().some(button => button.text() === 'Publicar')).toBe(true);
    expect(
      buttons().some(button => button.text() === 'Publicações e versões')
    ).toBe(false);
    const add = wrapper.get('[aria-haspopup="dialog"]');
    expect(add.text()).toBe('Adicionar novo documento');

    const prototype = HTMLDialogElement.prototype;
    const previous = Object.getOwnPropertyDescriptors(prototype);
    const showModal = vi.fn();
    const close = vi.fn();
    Object.defineProperties(prototype, {
      showModal: { configurable: true, value: showModal },
      close: { configurable: true, value: close },
    });
    try {
      await add.trigger('click');
      await flushPromises();
      expect(showModal).toHaveBeenCalledOnce();
      const dialog = wrapper.get('dialog[aria-label="Novo documento"]');
      expect(dialog.find('input[name=title]').exists()).toBe(true);
      expect(wrapper.text()).toContain('Guia interno');

      expect(wrapper.emitted('navigate')).toBeUndefined();

      await dialog
        .findAll('button')
        .find(button => button.text() === 'Cancelar')
        .trigger('click');
      expect(close).toHaveBeenCalledOnce();
      expect(wrapper.find('dialog').exists()).toBe(false);
      expect(wrapper.text()).toContain('Guia interno');

      await wrapper.setProps({ view: 'new' });
      await flushPromises();
      expect(wrapper.find('dialog').exists()).toBe(true);
      await wrapper.setProps({ view: 'administration' });
      expect(wrapper.find('dialog').exists()).toBe(false);
    } finally {
      ['showModal', 'close'].forEach(name => {
        if (previous[name])
          Object.defineProperty(prototype, name, previous[name]);
        else Reflect.deleteProperty(prototype, name);
      });
    }
    wrapper.unmount();
  });

  it('offers the native login when the user opens the direct link without a session', async () => {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue(response(401)));
    const wrapper = render();
    await flushPromises();
    expect(wrapper.find('input[type="password"]').exists()).toBe(true);
    expect(wrapper.text()).toContain('Entrar com minha conta JRC');
    wrapper.unmount();
  });
});
