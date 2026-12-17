import { ref } from 'vue';
import { mount } from '@vue/test-utils';
import MessageError from '../MessageError.vue';
import { useMessageContext } from '../provider';
import { MESSAGE_TYPES } from '../constants';

vi.mock('../provider', () => ({ useMessageContext: vi.fn() }));

beforeEach(() => {
  useMessageContext.mockReturnValue({
    isWhatsappCloud: ref(true),
    orientation: ref('right'),
    messageType: ref(MESSAGE_TYPES.OUTGOING),
    status: ref('failed'),
    createdAt: ref(Math.floor(Date.now() / 1000)),
    content: ref('Synthetic'),
    attachments: ref([]),
    meta: ref({}),
    additionalAttributes: ref({}),
    contentAttributes: ref({}),
  });
});

describe('WhatsApp failure explanation', () => {
  it('keeps the diagnostic on an already received message without offering an outbound retry', () => {
    useMessageContext().messageType.value = MESSAGE_TYPES.INCOMING;
    const wrapper = mount(MessageError, {
      props: { error: 'SYNTHETIC_CALLBACK_ERROR' },
    });
    expect(wrapper.text()).toContain('Received message');
    expect(wrapper.text()).toContain('SYNTHETIC_CALLBACK_ERROR');
    expect(wrapper.text()).not.toContain('Failed to send');
    expect(wrapper.find('button').exists()).toBe(false);
  });
  it('blocks a scoped direct WAID retry while its delivery is still unconfirmed', () => {
    useMessageContext().contentAttributes.value = {
      jrcDirectWaidRetryBlocked: true,
    };
    const wrapper = mount(MessageError, {
      props: { error: 'SYNTHETIC_LEGACY_ERROR' },
    });
    expect(wrapper.text()).toContain('WhatsApp send not confirmed');
    expect(wrapper.text()).toContain('SYNTHETIC_LEGACY_ERROR');
    expect(wrapper.text()).not.toContain('Delivered on WhatsApp');
    expect(wrapper.find('button').exists()).toBe(false);
  });
  it('displays the verified direct channel receipt and retains the earlier diagnostic without a retry', () => {
    useMessageContext().contentAttributes.value = {
      jrcDeliveryProjection: {
        kind: 'DIRECT_EVOLUTION_UNBOUND_V1',
        state: 'DELIVERED',
      },
    };
    const wrapper = mount(MessageError, {
      props: { error: 'SYNTHETIC_LEGACY_DIAGNOSTIC' },
    });
    expect(wrapper.text()).toContain('Delivered on WhatsApp');
    expect(wrapper.text()).toContain('SYNTHETIC_LEGACY_DIAGNOSTIC');
    expect(wrapper.text()).not.toContain('Failed to send');
    expect(wrapper.find('button').exists()).toBe(false);
  });
  it.each([
    ['MEDIA_DOWNLOAD_FAILED', 'READ', 'Read on WhatsApp'],
    ['MEDIA_NOT_FOUND', 'DELIVERED', 'Delivered on WhatsApp'],
    ['MEDIA_NOT_FOUND', 'SENT', 'Sent on WhatsApp'],
    ['MEDIA_DOWNLOAD_FAILED', null, 'WhatsApp send not confirmed'],
  ])(
    'separates mirror media error %s from channel evidence %s',
    (error, state, expected) => {
      useMessageContext().attachments.value = [{ id: 1 }];
      useMessageContext().contentAttributes.value = {
        jrcBrokerMessageId: 'd1000000-0000-4000-8000-000000000001',
        jrcDeliveryProjection: state
          ? { kind: 'BROKER_MIRROR_RECEIPT_V1', state }
          : undefined,
      };
      const wrapper = mount(MessageError, { props: { error } });
      expect(wrapper.text()).toContain(expected);
      expect(wrapper.text()).toContain(
        'Could not fetch the attachment for this conversation'
      );
      expect(wrapper.text()).toContain(error);
      expect(wrapper.text()).not.toContain('Failed to send');
      expect(wrapper.find('button').exists()).toBe(false);
    }
  );

  it('keeps ordinary failed messages on the original failure path', () => {
    useMessageContext().attachments.value = [{ id: 1 }];
    const wrapper = mount(MessageError, {
      props: { error: 'MEDIA_NOT_FOUND' },
    });
    expect(wrapper.text()).toContain('Failed to send');
    expect(wrapper.text()).not.toContain(
      'Could not fetch the attachment for this conversation'
    );
  });
  it.each([
    [null, 'WhatsApp send not confirmed'],
    [
      { version: 1, outcome: 'rejected', uncertain: false, accepted: false },
      'Failed to send',
    ],
  ])(
    'keeps a legacy durable reply safe from generic retry with transport proof %s',
    (diagnostic, label) => {
      useMessageContext().contentAttributes.value = {
        jrcBrokerLegacyUnconfirmed: true,
        jrcBrokerDelivery: diagnostic,
      };
      const wrapper = mount(MessageError, {
        props: { error: 'JRC_BROKER_DELIVERY_UNAVAILABLE' },
      });
      expect(wrapper.text()).toContain(label);
      expect(wrapper.find('button').exists()).toBe(false);
    }
  );

  it('keeps an uncertain Broker reply unconfirmed without offering a generic retry', () => {
    useMessageContext().contentAttributes.value = {
      jrcBrokerOutbound: { version: 1, state: 'PENDING' },
      jrcBrokerDelivery: { version: 1, outcome: 'unknown' },
    };
    const wrapper = mount(MessageError, {
      props: { error: 'JRC_BROKER_DELIVERY_UNAVAILABLE' },
    });
    expect(wrapper.text()).toContain('WhatsApp send not confirmed');
    expect(wrapper.text()).not.toContain('Failed to send');
    expect(wrapper.find('button').exists()).toBe(false);
  });

  it.each([
    ['queued', 'queued'],
    ['submitting', 'Submitting'],
    ['unknown', 'unconfirmed'],
    ['failed', 'rejected'],
  ])(
    'shows persisted retry %s after reload without presenting it as sent or permitting another retry',
    (state, label) => {
      useMessageContext().additionalAttributes.value = {
        whatsappRetry: { attemptId: 55, originalMessageId: 101, state },
      };
      const wrapper = mount(MessageError, { props: { error: '' } });
      expect(wrapper.text()).toContain(label);
      expect(wrapper.text()).toContain('101');
      expect(wrapper.text()).not.toContain('Failed to send');
      expect(wrapper.find('button').exists()).toBe(false);
    }
  );

  it.each([
    ['131049: Synthetic restriction', 0],
    ['131026: Synthetic undeliverable', 0],
    ['131049: Synthetic restriction', 2 * 86400],
    ['131026: Synthetic undeliverable', 2 * 86400],
  ])(
    'allows a manual template retry for %s at age %s without an inline explanation',
    (error, age) => {
      const context = useMessageContext();
      context.createdAt.value = Math.floor(Date.now() / 1000) - age;
      context.additionalAttributes.value = {
        templateParams: { name: 'synthetic_retry' },
      };
      const wrapper = mount(MessageError, { props: { error } });
      expect(wrapper.text()).toContain(error);
      expect(wrapper.text()).toContain('Failed to send');
      expect(wrapper.find('[role="status"]').exists()).toBe(false);
      expect(wrapper.find('button').exists()).toBe(true);
      wrapper.find('button').trigger('click');
      expect(wrapper.emitted('retry')).toHaveLength(1);
    }
  );

  it('keeps failure details in the tooltip without adding a paragraph to the conversation', () => {
    const context = useMessageContext();
    context.meta.value = { error: 'Retry blocked for review' };
    const wrapper = mount(MessageError, {
      props: { error: 'Synthetic timeout' },
    });
    const tooltip = wrapper.find('.group > .absolute');
    expect(tooltip.text()).toContain('Synthetic timeout');
    expect(tooltip.text()).toContain('Retry blocked for review');
    expect(wrapper.text()).toContain('Failed to send');
    expect(wrapper.find('[role="status"]').exists()).toBe(false);
  });

  it('shows a backend denial in the tooltip when no provider error is present', () => {
    useMessageContext().meta.value = {
      error: 'Retry unavailable during cooldown',
    };
    const wrapper = mount(MessageError, { props: { error: '' } });
    const tooltip = wrapper.find('.group > .absolute');
    expect(tooltip.exists()).toBe(true);
    expect(tooltip.text()).toContain('Retry unavailable during cooldown');
    expect(wrapper.find('[role="status"]').exists()).toBe(false);
  });

  it('preserves the provider error when legacy metadata is null', () => {
    useMessageContext().meta.value = null;
    const wrapper = mount(MessageError, {
      props: { error: 'Synthetic provider failure' },
    });
    expect(wrapper.find('.group > .absolute').text()).toContain(
      'Synthetic provider failure'
    );
  });

  it('keeps manual experiment retry available without adding a policy explanation', () => {
    const wrapper = mount(MessageError, {
      props: { error: '130472: Synthetic experiment' },
    });
    expect(wrapper.text()).toContain('130472');
    expect(wrapper.text().toLowerCase()).toContain('experiment');
    expect(wrapper.text()).not.toContain('Meta');
    expect(wrapper.find('[role="status"]').exists()).toBe(false);
    expect(wrapper.find('button').exists()).toBe(true);
  });

  it('permits a manual Cloud template retry outside the 24-hour service window', () => {
    const context = useMessageContext();
    context.createdAt.value = Math.floor(Date.now() / 1000) - 2 * 86400;
    context.additionalAttributes.value = {
      templateParams: { name: 'synthetic_retry' },
    };
    const wrapper = mount(MessageError, {
      props: { error: '130472: Synthetic experiment' },
    });
    expect(wrapper.find('button').exists()).toBe(true);
  });

  it('preserves the age limit for an ordinary message without template metadata', () => {
    useMessageContext().createdAt.value =
      Math.floor(Date.now() / 1000) - 2 * 86400;
    const wrapper = mount(MessageError, {
      props: { error: 'Synthetic ordinary error' },
    });
    expect(wrapper.find('button').exists()).toBe(false);
  });

  it('preserves the age limit for template metadata on a non-Cloud provider', () => {
    const context = useMessageContext();
    context.isWhatsappCloud.value = false;
    context.createdAt.value = Math.floor(Date.now() / 1000) - 2 * 86400;
    context.additionalAttributes.value = {
      templateParams: { name: 'synthetic_retry' },
    };
    const wrapper = mount(MessageError, {
      props: { error: 'Synthetic provider error' },
    });
    expect(wrapper.find('button').exists()).toBe(false);
  });

  it('preserves the existing retry control for the same error on a non-Cloud provider', () => {
    useMessageContext().isWhatsappCloud.value = false;
    const wrapper = mount(MessageError, {
      props: { error: '131026: Synthetic undeliverable' },
    });
    expect(wrapper.find('button').exists()).toBe(true);
    expect(wrapper.text()).not.toContain('Verify the destination');
  });

  it('preserves a legacy failure when optional metadata is null', () => {
    useMessageContext().additionalAttributes.value = null;
    const wrapper = mount(MessageError, {
      props: { error: '131026: Synthetic destination' },
    });
    expect(wrapper.text()).toContain('131026');
    expect(wrapper.find('button').exists()).toBe(false);
  });

  it('retains the retry control for an unrelated existing error', () => {
    const wrapper = mount(MessageError, {
      props: { error: 'Synthetic email error' },
    });
    expect(wrapper.find('button').exists()).toBe(true);
  });
});
