import { flushPromises, mount } from '@vue/test-utils';
import { createI18n } from 'vue-i18n';
import { afterEach, expect, it, vi } from 'vitest';
import Publications from './Publications.vue';
import messages from './pt_BR.json';

afterEach(() => vi.unstubAllGlobals());

it('keeps document details and audience when attaching files before publishing', async () => {
  const fetcher = vi.fn(async () => ({
    ok: true,
    status: 201,
    json: async () => ({ id: 7 }),
  }));
  vi.stubGlobal('fetch', fetcher);
  const base = '/portal/manual-de-cultura/api/accounts/1';
  const wrapper = mount(Publications, {
    props: {
      base,
      startOpen: true,
      setup: {
        versions: [],
        units: [
          { id: 3, company: 'Grupo JRC', name: 'Suporte' },
          { id: 4, company: 'Grupo JRC', name: 'Operações' },
        ],
      },
    },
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
  try {
    await wrapper.get('[name=title]').setValue('Guia de atendimento');
    await wrapper.get('[name=document_code]').setValue('POP-01');
    await wrapper.get('[name=category]').setValue('procedure');
    await wrapper.get('[name=description]').setValue('Como registrar chamados');
    await wrapper.get('input[value="4"]').setValue(true);
    const pdf = new File(['%PDF-1.7'], 'guia.pdf');
    const docx = new File(['example'], 'material.docx');
    const input = wrapper.get('input[type=file]');
    Object.defineProperty(input.element, 'files', { value: [pdf, docx] });
    await input.trigger('change');

    const submitter = wrapper.get('button[value=publish]').element;
    wrapper.get('form').element.dispatchEvent(
      new SubmitEvent('submit', {
        bubbles: true,
        cancelable: true,
        submitter,
      })
    );
    await flushPromises();

    expect(fetcher).toHaveBeenCalledOnce();
    const [path, { body }] = fetcher.mock.calls[0];
    expect(path).toBe(`${base}/admin/versions`);
    expect(body.get('title')).toBe('Guia de atendimento');
    expect(body.get('document_code')).toBe('POP-01');
    expect(body.get('category')).toBe('procedure');
    expect(body.get('description')).toBe('Como registrar chamados');
    expect(body.getAll('unit_ids[]')).toEqual(['4']);
    expect(body.get('pdf_files[]').name).toBe('guia.pdf');
    expect(body.get('docx_files[]').name).toBe('material.docx');
    expect(body.get('publish')).toBe('true');
  } finally {
    wrapper.unmount();
  }
});
