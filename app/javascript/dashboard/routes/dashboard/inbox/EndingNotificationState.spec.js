import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import API from 'dashboard/api/jrcContactCenter';
import EndingNotificationState from './EndingNotificationState.vue';

vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { retryEndingNotification: vi.fn() },
}));
const failed = () => ({
  id: '3',
  state: 'failed',
  result_code: 'delivery_failure',
  attempt_count: 1,
  last_attempted_at: '2026-11-28T12:00:00Z',
  delivered_at: null,
  review: {
    expected_execution_id: '4',
    expected_lock_version: 1,
    expected_result_code: 'delivery_failure',
  },
});
const recorded = () => ({
  data: {
    account_id: '1',
    recorded: true,
    notification: {
      ...failed(),
      state: 'pending',
      result_code: null,
      review: null,
    },
  },
});
const create = (props = {}) =>
  mount(EndingNotificationState, {
    props: {
      accountId: '1',
      qualificationId: '2',
      executionId: '4',
      authorityKey: 'native-actor-7',
      notification: failed(),
      ...props,
    },
  });
const review = async wrapper => {
  await wrapper.get('[data-review-ending-notification]').trigger('click');
  await wrapper.get('[data-confirm-ending-notification]').setValue(true);
};
enableAutoUnmount(afterEach);
beforeEach(() => {
  vi.clearAllMocks();
  API.retryEndingNotification.mockResolvedValue(recorded());
});

describe('independent notice recovery in the existing ending history', () => {
  it('shows the actual failed state without retrying or requesting another destination operation', () => {
    const wrapper = create();
    expect(wrapper.get('[data-ending-notification-status]').text()).toContain(
      'FAILED'
    );
    expect(wrapper.find('[data-ending-notification-review]').exists()).toBe(
      false
    );
    expect(API.retryEndingNotification).not.toHaveBeenCalled();
  });

  it('requires both an explicit review and confirmation before the single selected notice POST', async () => {
    const wrapper = create();
    await wrapper.get('[data-review-ending-notification]').trigger('click');
    expect(
      wrapper.get('[data-submit-ending-notification]').attributes('disabled')
    ).toBeDefined();
    expect(API.retryEndingNotification).not.toHaveBeenCalled();
    await wrapper.get('[data-confirm-ending-notification]').setValue(true);
    await wrapper.get('[data-submit-ending-notification]').trigger('click');
    await flushPromises();
    expect(API.retryEndingNotification).toHaveBeenCalledTimes(1);
    expect(API.retryEndingNotification).toHaveBeenCalledWith(
      '1',
      '2',
      '3',
      failed().review,
      { signal: expect.any(AbortSignal) }
    );
    expect(wrapper.emitted('refresh')).toHaveLength(1);
    expect(wrapper.text()).toContain('RECORDED');
  });

  it('prevents double submission and does not let ordinary parent control locking discard the active request', async () => {
    let resolve;
    API.retryEndingNotification.mockImplementationOnce(
      () =>
        new Promise(done => {
          resolve = done;
        })
    );
    const wrapper = create();
    await review(wrapper);
    await wrapper.get('[data-submit-ending-notification]').trigger('click');
    await wrapper.setProps({ disabled: true });
    await wrapper.get('[data-submit-ending-notification]').trigger('click');
    expect(API.retryEndingNotification).toHaveBeenCalledTimes(1);
    expect(API.retryEndingNotification.mock.calls[0][4].signal.aborted).toBe(
      false
    );
    resolve(recorded());
    await flushPromises();
    expect(wrapper.emitted('refresh')).toHaveLength(1);
    expect(wrapper.emitted('busy')).toEqual([[true], [false]]);
  });

  it('preserves the reviewed notice after a lost response, removes confirmation and never retries automatically', async () => {
    API.retryEndingNotification.mockRejectedValueOnce(
      new Error('SYNTHETIC lost response')
    );
    const wrapper = create();
    await review(wrapper);
    await wrapper.get('[data-submit-ending-notification]').trigger('click');
    await flushPromises();
    expect(wrapper.text()).toContain('UNKNOWN');
    expect(wrapper.find('[data-ending-notification-review]').exists()).toBe(
      true
    );
    expect(
      wrapper.get('[data-confirm-ending-notification]').element.checked
    ).toBe(false);
    expect(
      wrapper.get('[data-submit-ending-notification]').attributes('disabled')
    ).toBeDefined();
    expect(API.retryEndingNotification).toHaveBeenCalledTimes(1);
    expect(wrapper.emitted('refresh')).toBeUndefined();
  });

  it.each([{ accountId: '9' }, { authorityKey: 'native-actor-8' }])(
    'discards a late response after a native authority change %j',
    async props => {
      let resolve;
      API.retryEndingNotification.mockImplementationOnce(
        () =>
          new Promise(done => {
            resolve = done;
          })
      );
      const wrapper = create();
      await review(wrapper);
      await wrapper.get('[data-submit-ending-notification]').trigger('click');
      await wrapper.setProps(props);
      expect(API.retryEndingNotification.mock.calls[0][4].signal.aborted).toBe(
        true
      );
      resolve(recorded());
      await flushPromises();
      expect(wrapper.emitted('refresh')).toBeUndefined();
      expect(wrapper.text()).not.toContain('RECORDED');
      expect(wrapper.find('[data-ending-notification-review]').exists()).toBe(
        false
      );
    }
  );

  it.each([401, 403, 404])(
    'does not expose backend error content after current access returns %s',
    async status => {
      API.retryEndingNotification.mockRejectedValueOnce({
        response: { status, data: { message: 'SYNTHETIC PRIVATE DETAILS' } },
      });
      const wrapper = create();
      await review(wrapper);
      await wrapper.get('[data-submit-ending-notification]').trigger('click');
      await flushPromises();
      expect(wrapper.text()).toContain('DENIED');
      expect(wrapper.text()).not.toContain('SYNTHETIC PRIVATE DETAILS');
      expect(wrapper.find('[data-ending-notification-review]').exists()).toBe(
        false
      );
      expect(wrapper.emitted('refresh')).toBeUndefined();
    }
  );

  it('requires a new review after a stale receipt and does not claim the notification was sent', async () => {
    API.retryEndingNotification.mockRejectedValueOnce({
      response: { status: 409 },
    });
    const wrapper = create();
    await review(wrapper);
    await wrapper.get('[data-submit-ending-notification]').trigger('click');
    await flushPromises();
    expect(wrapper.text()).toContain('CONFLICT');
    expect(
      wrapper.get('[data-confirm-ending-notification]').element.checked
    ).toBe(false);
    expect(wrapper.text()).not.toContain('RECORDED');
    expect(wrapper.emitted('refresh')).toBeUndefined();
  });

  it('withholds retry on read-only history and on a terminal deactivation barrier', () => {
    const wrapper = create({ readOnly: true });
    const blocked = create({
      notification: {
        ...failed(),
        state: 'blocked',
        result_code: 'deactivated',
        review: null,
      },
    });
    expect(wrapper.find('[data-review-ending-notification]').exists()).toBe(
      false
    );
    expect(blocked.find('[data-review-ending-notification]').exists()).toBe(
      false
    );
    expect(blocked.get('[data-ending-notification-status]').text()).toContain(
      'BLOCKED'
    );
    expect(API.retryEndingNotification).not.toHaveBeenCalled();
  });

  it('does not render or submit an invalid receipt from a foreign native execution', () => {
    const wrapper = create({
      notification: {
        ...failed(),
        review: { ...failed().review, expected_execution_id: '99' },
      },
    });
    expect(wrapper.find('[data-ending-notification-state]').exists()).toBe(
      false
    );
    expect(API.retryEndingNotification).not.toHaveBeenCalled();
  });
});
