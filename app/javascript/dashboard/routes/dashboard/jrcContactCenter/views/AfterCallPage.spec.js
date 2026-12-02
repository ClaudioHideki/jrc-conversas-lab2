import { afterEach, beforeEach, expect, it, vi } from 'vitest';
import { reactive, ref } from 'vue';
import {
  enableAutoUnmount,
  flushPromises,
  shallowMount,
} from '@vue/test-utils';
import API from 'dashboard/api/jrcContactCenter';
import AfterCallPage from './AfterCallPage.vue';
import { routes } from '../routes';

const mocks = vi.hoisted(() => ({
  route: null,
  actor: null,
  closing: null,
  options: null,
  replace: vi.fn(),
}));
vi.mock('vue-router', () => ({
  useRoute: () => mocks.route,
  useRouter: () => ({ replace: mocks.replace }),
}));
vi.mock('vue-i18n', () => ({
  useI18n: () => ({ t: (key, values) => values?.time || key }),
}));
vi.mock('dashboard/composables/store', () => ({
  useMapGetter: () => mocks.actor,
}));
vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { context: vi.fn() },
}));
vi.mock('../../inbox/useAttendanceClosing', () => ({
  useAttendanceClosing: options => {
    mocks.options = options;
    return mocks.closing;
  },
}));
const render = () =>
  shallowMount(AfterCallPage, {
    global: { stubs: { RouterLink: { template: '<a><slot /></a>' } } },
  });
enableAutoUnmount(afterEach);
beforeEach(() => {
  mocks.route = reactive({ params: { accountId: '1' }, query: {} });
  mocks.actor = ref({
    id: 4,
    type: 'User',
    accounts: [
      { id: 1, role: 'agent', permissions: ['jrc_contact_center_operate'] },
    ],
  });
  mocks.replace.mockReset();
  mocks.closing = {
    pending: ref({ id: 10 }),
    records: ref([]),
    agent: ref({ account_user_id: 8 }),
    elapsed: ref(125),
    limit: ref(60),
    overdue: ref(true),
    reason: ref('order'),
    result: ref(''),
    note: ref('SYNTHETIC draft'),
    saving: ref(false),
    loading: ref(false),
    error: ref(false),
    writeFailure: ref(''),
    pendingAttendance: ref(null),
    confirmation: ref(null),
    confirmationScope: ref('SYNTHETIC:10'),
    canConfirmReason: ref(true),
    load: vi.fn(),
    saveDraft: vi.fn(),
    confirmReason: vi.fn(),
    complete: vi.fn(),
    forms: {
      present: ref(false),
      reasonCodes: ref([]),
      reasonOptions: ref([]),
      reasonRequired: ref(false),
      reasonRevision: ref(null),
      selected: ref(null),
      values: ref({}),
      loading: ref(false),
      error: ref(false),
      ready: ref(true),
      update: vi.fn(),
      load: vi.fn(),
    },
    draft: {
      dirty: ref(true),
      conflict: ref(false),
      remote: ref(null),
      canUseRemote: ref(false),
      canReapply: ref(false),
      canSave: ref(true),
      saved: ref(false),
      useRemote: vi.fn(),
      reapply: vi.fn(),
    },
  };
  API.context
    .mockReset()
    .mockResolvedValue({ data: { capabilities: { operate: true } } });
});

it('routes the real after-call entry point through the existing operate permission', async () => {
  const route = routes[0].children.find(
    row => row.name === 'jrc_contact_center_after_call'
  );
  expect(route.meta.permissions).toEqual(['jrc_contact_center_operate']);
  expect((await route.component()).default).toBe(AfterCallPage);
  expect(route.props).toBeUndefined();
});
it('hides the draft until the current native context has responded', async () => {
  let resolve;
  API.context.mockImplementation(
    () =>
      new Promise(done => {
        resolve = done;
      })
  );
  const wrapper = render();
  expect(
    wrapper.findComponent({ name: 'PendingQualificationForm' }).exists()
  ).toBe(false);
  expect(mocks.options.enabled.value).toBe(false);
  resolve({ data: { capabilities: { operate: true } } });
  await flushPromises();
  expect(mocks.options.enabled.value).toBe(true);
});
it('reuses the native draft, explicit confirmation, completion and independent history', async () => {
  const wrapper = render();
  await flushPromises();
  const form = wrapper.findComponent({ name: 'PendingQualificationForm' });
  expect(form.props('note')).toBe('SYNTHETIC draft');
  form.vm.$emit('save');
  form.vm.$emit('confirm-reason');
  form.vm.$emit('complete');
  expect(mocks.closing.saveDraft).toHaveBeenCalledTimes(1);
  expect(mocks.closing.confirmReason).toHaveBeenCalledTimes(1);
  expect(mocks.closing.complete).toHaveBeenCalledTimes(1);
  expect(
    wrapper
      .findComponent({ name: 'EndingAttemptHistory' })
      .props('qualificationId')
  ).toBe(10);
  expect(wrapper.get('[data-acw-elapsed]').text()).toBe('02:05');
  expect(wrapper.get('[data-acw-limit]').text()).toBe('01:00');
});
it.each([false, 'true', 1])(
  'does not grant operate from a non-boolean capability: %s',
  async operate => {
    API.context.mockResolvedValue({ data: { capabilities: { operate } } });
    const wrapper = render();
    await flushPromises();
    expect(
      wrapper.findComponent({ name: 'PendingQualificationForm' }).exists()
    ).toBe(false);
    expect(wrapper.get('[data-after-call-denied]').exists()).toBe(true);
    expect(mocks.options.enabled.value).toBe(false);
  }
);
it('fails closed on context failure and offers an explicit fresh retry', async () => {
  API.context.mockRejectedValueOnce(new Error('SYNTHETIC network'));
  const wrapper = render();
  await flushPromises();
  expect(mocks.options.enabled.value).toBe(false);
  await wrapper.get('button').trigger('click');
  await flushPromises();
  expect(API.context).toHaveBeenCalledTimes(2);
  expect(mocks.options.enabled.value).toBe(true);
});
it('rejects a stale account context response after switching accounts', async () => {
  let resolve;
  API.context
    .mockImplementationOnce(
      () =>
        new Promise(done => {
          resolve = done;
        })
    )
    .mockResolvedValueOnce({ data: { capabilities: { operate: false } } });
  const wrapper = render();
  mocks.route.params.accountId = '2';
  await flushPromises();
  resolve({ data: { capabilities: { operate: true } } });
  await flushPromises();
  expect(mocks.options.props.accountId).toBe('2');
  expect(mocks.options.enabled.value).toBe(false);
  expect(
    wrapper.findComponent({ name: 'PendingQualificationForm' }).exists()
  ).toBe(false);
});
it('withdraws the form immediately during a same-account actor authority refresh', async () => {
  const wrapper = render();
  await flushPromises();
  API.context.mockImplementation(() => new Promise(() => {}));
  mocks.actor.value.accounts[0].permissions = [];
  expect(mocks.options.enabled.value).toBe(false);
  await flushPromises();
  expect(
    wrapper.findComponent({ name: 'PendingQualificationForm' }).exists()
  ).toBe(false);
});
it('clears access on logout without querying a new anonymous context', async () => {
  const wrapper = render();
  await flushPromises();
  mocks.actor.value = null;
  await flushPromises();
  expect(API.context).toHaveBeenCalledTimes(1);
  expect(mocks.options.enabled.value).toBe(false);
  expect(
    wrapper.findComponent({ name: 'PendingQualificationForm' }).exists()
  ).toBe(false);
});
it('restores native voice or conversation selectors without creating an attendance', async () => {
  mocks.closing.draft.dirty.value = false;
  render();
  await flushPromises();
  mocks.options.restoreSelection({ call_session_id: 18 });
  expect(mocks.replace).toHaveBeenLastCalledWith({
    query: { callId: '18', conversationId: undefined },
  });
  mocks.options.restoreSelection({ conversation_display_id: 7 });
  expect(mocks.replace).toHaveBeenLastCalledWith({
    query: { callId: undefined, conversationId: '7' },
  });
  mocks.route.query.conversationId = '7';
  expect(mocks.options.isVoice.value).toBe(false);
  expect(mocks.options.props.currentConversationId).toBe('7');
});
it.each(['dirty', 'conflict'])(
  'does not replace the selected attendance while a native draft needs %s review',
  async state => {
    mocks.closing.draft.dirty.value = false;
    mocks.closing.draft[state].value = true;
    const wrapper = render();
    await flushPromises();
    mocks.options.restoreSelection({ call_session_id: 19 });
    expect(mocks.replace).not.toHaveBeenCalled();
    expect(
      wrapper.findComponent({ name: 'PendingQualificationForm' }).props('note')
    ).toBe('SYNTHETIC draft');
    mocks.closing.draft[state].value = false;
    mocks.closing.saving.value = true;
    mocks.options.restoreSelection({ call_session_id: 19 });
    expect(mocks.replace).not.toHaveBeenCalled();
    mocks.closing.saving.value = false;
    mocks.options.restoreSelection({ call_session_id: 19 });
    expect(mocks.replace).toHaveBeenCalledTimes(1);
  }
);
it('distinguishes a verified empty state from an in-flight read and completed history', async () => {
  mocks.closing.pending.value = null;
  mocks.closing.agent.value = null;
  const wrapper = render();
  await flushPromises();
  expect(wrapper.find('[data-after-call-empty]').exists()).toBe(false);
  mocks.closing.agent.value = { account_user_id: 8 };
  await flushPromises();
  expect(wrapper.find('[data-after-call-empty]').exists()).toBe(true);
  mocks.closing.records.value = [
    { id: 10, completed_at: '2026-12-02T12:00:00Z' },
  ];
  await flushPromises();
  expect(wrapper.find('[data-qualification-completed]').exists()).toBe(true);
  expect(wrapper.find('[data-after-call-empty]').exists()).toBe(false);
});
it('keeps conflict reconciliation explicit and delegates each choice to the native draft', async () => {
  mocks.closing.draft.conflict.value = true;
  mocks.closing.draft.remote.value = { notes: 'SYNTHETIC remote' };
  const wrapper = render();
  await flushPromises();
  const review = wrapper.findComponent({ name: 'QualificationDraftReview' });
  expect(review.props('current')).toEqual({ notes: 'SYNTHETIC remote' });
  review.vm.$emit('use-remote');
  review.vm.$emit('reapply');
  expect(mocks.closing.draft.useRemote).toHaveBeenCalledTimes(1);
  expect(mocks.closing.draft.reapply).toHaveBeenCalledTimes(1);
});
