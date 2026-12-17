import { flushPromises, mount } from '@vue/test-utils';
import { createI18n } from 'vue-i18n';
import { afterEach, describe, expect, it, vi } from 'vitest';
import ManualReading from './ManualReading.vue';
import ManualDocument from './ManualDocument.vue';
import messages from './pt_BR.json';

const base = '/portal/manual-de-cultura/api/accounts/7';
const current = {
  id: 19,
  grant_id: 8,
  title: 'Manual atual',
  number: 2,
  unit: 'Unidade',
  current: true,
  confirmed_at: null,
  files: [{ kind: 'pdf' }, { kind: 'pptx' }, { kind: 'docx' }],
};
const previous = {
  ...current,
  id: 18,
  title: 'Manual anterior',
  number: 1,
  current: false,
  confirmed_at: '2026-11-23T13:00:00Z',
};

const button = (wrapper, label) =>
  wrapper.findAll('button').find(item => item.text() === label);

const render = props =>
  mount(ManualReading, {
    props: { base, entries: [current, previous], ...props },
    global: {
      stubs: { ManualDocument: true },
      plugins: [
        createI18n({
          legacy: false,
          locale: 'pt_BR',
          messages: { pt_BR: messages },
        }),
      ],
    },
  });

afterEach(() => {
  vi.unstubAllGlobals();
  vi.restoreAllMocks();
});

function mockDialog(wrapper) {
  Object.assign(wrapper.get('dialog').element, {
    showModal: vi.fn(),
    close: vi.fn(),
  });
}

describe('Manual de Cultura reader', () => {
  it('combines the document type and normalized search in the library', async () => {
    const wrapper = render({
      entries: [
        current,
        {
          ...current,
          id: 20,
          title: 'Política de operações',
          category: 'policy',
          document_code: 'POL-01',
        },
      ],
    });
    await button(wrapper, 'Políticas e normas').trigger('click');
    await wrapper.get('input[type="search"]').setValue('operacoes');
    const library = wrapper
      .findAll('section')
      .find(
        item =>
          item.element
            .querySelector(':scope > header > h2')
            ?.textContent.trim() === 'Documentos disponíveis'
      );
    expect(library.text()).toContain('Política de operações');
    expect(library.text()).not.toContain('Manual atual');
    await wrapper.get('input[type="search"]').setValue('POL-01');
    expect(library.text()).toContain('Política de operações');
    wrapper.unmount();
  });

  it('posts the shown version and bound grant once and confirms the persisted response', async () => {
    let finish;
    const fetcher = vi.fn(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    vi.stubGlobal('fetch', fetcher);
    const wrapper = render();
    await button(wrapper, 'Ler').trigger('click');
    expect(wrapper.getComponent(ManualDocument).props('src')).toBe(
      `${base}/versions/19/files/pdf`
    );
    expect(wrapper.get('a[href$="?download=1"]').attributes('href')).toBe(
      `${base}/versions/19/files/pdf?download=1`
    );
    expect(wrapper.get('a[href$="/files/docx"]').text()).toBe(
      'Baixar material Word'
    );
    expect(wrapper.get('a[href$="/files/pptx"]').text()).toBe(
      'Baixar material PPTX'
    );
    expect(wrapper.get('img[alt="Grupo JRC"]').attributes('src')).toContain(
      'jrc-culture-group.jpg'
    );
    mockDialog(wrapper);
    await button(wrapper, 'Confirmo que recebi e li').trigger('click');
    const confirm = button(wrapper, 'Assinar e confirmar');
    await wrapper.get('dialog form').trigger('submit');
    expect(confirm.attributes('disabled')).toBeDefined();
    await wrapper.get('dialog form').trigger('submit');
    expect(fetcher).toHaveBeenCalledTimes(1);
    expect(fetcher).toHaveBeenCalledWith(
      `${base}/versions/19/confirm`,
      expect.objectContaining({
        method: 'POST',
        body: JSON.stringify({ grant_id: 8, signature_method: 'profile' }),
        credentials: 'same-origin',
      })
    );
    finish({
      ok: true,
      status: 200,
      json: async () => ({
        ...current,
        confirmed_at: '2026-11-23T13:00:00Z',
      }),
    });
    await flushPromises();
    expect(wrapper.text()).toContain('Ciência registrada com sucesso.');
    expect(wrapper.emitted('changed')).toHaveLength(1);
  });

  it('lets the employee open a preserved version without offering a new confirmation', async () => {
    const wrapper = render({ history: true });
    expect(wrapper.text()).toContain('Manual anterior');
    await wrapper.findAll('button').at(-1).trigger('click');
    expect(wrapper.getComponent(ManualDocument).props('src')).toBe(
      `${base}/versions/18/files/pdf`
    );
    expect(button(wrapper, 'Confirmo que recebi e li')).toBeUndefined();
  });

  it('lists all files in a Word-only version without mounting the PDF viewer', async () => {
    const entries = [
      {
        ...current,
        files: [
          { id: 21, kind: 'docx', filename: 'Manual.docx' },
          { id: 22, kind: 'docx', filename: 'Anexo.docx' },
        ],
      },
    ];
    const wrapper = render({ entries });
    await button(wrapper, 'Ler').trigger('click');
    expect(wrapper.findComponent(ManualDocument).exists()).toBe(false);
    expect(wrapper.get('a[href$="asset_id=21"]').text()).toBe('Manual.docx');
    expect(wrapper.get('a[href$="asset_id=22"]').text()).toBe('Anexo.docx');
    expect(button(wrapper, 'Confirmo que recebi e li')).toBeDefined();
  });

  it('switches the reader between PDFs from the same version', async () => {
    const entries = [
      {
        ...current,
        files: [
          { id: 21, kind: 'pdf', filename: 'Manual.pdf' },
          { id: 22, kind: 'pdf', filename: 'Anexo.pdf' },
        ],
      },
    ];
    const wrapper = render({ entries });
    await button(wrapper, 'Ler').trigger('click');
    expect(wrapper.getComponent(ManualDocument).props('src')).toBe(
      `${base}/versions/19/files/pdf?asset_id=21`
    );
    await wrapper.get('select').setValue('22');
    expect(wrapper.getComponent(ManualDocument).props('src')).toBe(
      `${base}/versions/19/files/pdf?asset_id=22`
    );
  });

  it('keeps the selected manual visible when it is superseded during confirmation', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn().mockResolvedValue({
        ok: false,
        status: 409,
        json: async () => ({ code: 'version_unavailable' }),
      })
    );
    const wrapper = render();
    await button(wrapper, 'Ler').trigger('click');
    mockDialog(wrapper);
    await button(wrapper, 'Confirmo que recebi e li').trigger('click');
    await wrapper.get('dialog form').trigger('submit');
    await flushPromises();
    expect(wrapper.find('[role="alert"]').text()).toContain('substituída');
    expect(wrapper.emitted('changed')).toBeUndefined();
    expect(wrapper.getComponent(ManualDocument).props('src')).toContain(
      '/versions/19/'
    );
  });
});
