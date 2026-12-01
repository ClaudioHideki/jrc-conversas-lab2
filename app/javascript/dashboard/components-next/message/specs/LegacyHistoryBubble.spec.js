import { flushPromises, shallowMount } from '@vue/test-utils';
import { ref } from 'vue';
import LegacyHistoryBubble from '../bubbles/LegacyHistory.vue';
import { useMessageContext } from '../provider.js';

vi.mock('../provider.js', () => ({ useMessageContext: vi.fn() }));

afterEach(() => vi.unstubAllGlobals());

describe('Legacy history attachments', () => {
  it('checks the original attachment through the authenticated route and reports revocation', async () => {
    const attachmentPath =
      '/api/v1/accounts/4/conversations/7/legacy_history/attachments/9';
    const get = vi.fn().mockRejectedValue({ response: { status: 403 } });
    vi.stubGlobal('axios', { get });
    useMessageContext.mockReturnValue({
      attachments: ref([
        {
          id: 9,
          filename: 'invoice.pdf',
          legacyDownloadUrl: attachmentPath,
          dataUrl: 'https://example.test/ignored.pdf',
        },
      ]),
      content: ref('Original message'),
      legacyAttachmentUnavailable: ref(false),
    });
    const wrapper = shallowMount(LegacyHistoryBubble, {
      global: {
        stubs: { BaseBubble: { template: '<div><slot /></div>' } },
      },
    });

    expect(wrapper.find('a').exists()).toBe(false);
    expect(wrapper.get('button').text()).toBe('Download invoice.pdf');
    await wrapper.get('button').trigger('click');
    await flushPromises();

    expect(get).toHaveBeenCalledWith(attachmentPath, {
      responseType: 'blob',
      signal: expect.any(AbortSignal),
      timeout: 30000,
    });
    expect(wrapper.get('[role="alert"]').text()).toBe('Attachment unavailable');
    expect(wrapper.text()).toContain('Original message');
    wrapper.unmount();
  });
});
