import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { reactive, ref } from 'vue';
import {
  enableAutoUnmount,
  flushPromises,
  shallowMount,
} from '@vue/test-utils';
import API from 'dashboard/api/jrcContactCenter';
import ReportsPage from './ReportsPage.vue';
import VisualShowcasePage from '../components/visual/VisualShowcasePage.vue';
import VisualStatusBadge from '../components/visual/VisualStatusBadge.vue';

const mocks = vi.hoisted(() => ({ route: null, user: null }));
vi.mock('vue-router', () => ({ useRoute: () => mocks.route }));
vi.mock('dashboard/composables/store', () => ({
  useMapGetter: () => mocks.user,
}));
vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { reportSummary: vi.fn() },
}));
const render = () =>
  shallowMount(ReportsPage, {
    global: {
      stubs: { VisualSectionCard: { template: '<section><slot /></section>' } },
    },
  });
const screen = wrapper =>
  wrapper.findComponent(VisualShowcasePage).props('screen');
const response = (metrics = {}, account = '1') => ({
  data: {
    account_id: account,
    metrics: { from: '2026-11-01', to: '2026-11-30', ...metrics },
  },
});

enableAutoUnmount(afterEach);
beforeEach(() => {
  vi.clearAllMocks();
  mocks.route = reactive({ params: { accountId: '1' } });
  mocks.user = ref({
    id: 4,
    type: 'User',
    accounts: [{ id: 1, custom_role_id: 7 }],
  });
  API.reportSummary.mockResolvedValue(response());
});

describe('native report observations and current authority', () => {
  it('does not show illustrative values, trends or actions while pending or denied', async () => {
    let reject;
    API.reportSummary.mockImplementationOnce(
      () =>
        new Promise((resolve, fail) => {
          reject = fail;
        })
    );
    const wrapper = render();
    expect(screen(wrapper).metrics.map(item => item.value)).toEqual([
      '—',
      '—',
      '—',
      '—',
    ]);
    expect(screen(wrapper).actions).toEqual([]);
    expect(screen(wrapper).primary).toBeNull();
    expect(screen(wrapper).secondary).toBeNull();
    expect(wrapper.findComponent(VisualShowcasePage).props()).toMatchObject({
      showDemoBadge: false,
      overviewOnly: true,
    });
    reject(new Error('SYNTHETIC denied report'));
    await flushPromises();
    expect(
      screen(wrapper).metrics.every(
        item => item.trend === '' && item.value === '—'
      )
    ).toBe(true);
    expect(screen(wrapper).status.tone).toBe('ruby');
    expect(
      wrapper
        .findAllComponents(VisualStatusBadge)
        .map(item => item.props('label'))
    ).toEqual(['—', '—', '—', '—', '—']);
  });

  it.each([0, '0'])(
    'preserves observed zero duration %j without claiming NPS or abandonment rate',
    async duration => {
      API.reportSummary.mockResolvedValueOnce(
        response({
          offered_count: 0,
          abandoned_count: 0,
          tma_seconds: duration,
        })
      );
      const wrapper = render();
      await flushPromises();
      expect(screen(wrapper).metrics.map(item => item.value)).toEqual([
        0,
        0,
        '00:00',
        '—',
      ]);
      expect(screen(wrapper).metrics[1].label).toBe('Abandonadas');
      expect(screen(wrapper).metrics[2].detail).toContain(
        'tempo em conversação'
      );
      expect(screen(wrapper).metrics[3].detail).toContain('pendente');
    }
  );

  it.each([62.75, '62.75'])(
    'shows native decimal duration %j without substituting unavailable catalog values',
    async duration => {
      API.reportSummary.mockResolvedValueOnce(
        response({
          offered_count: 12,
          abandoned_count: 3,
          answered_count: 7,
          tma_seconds: duration,
        })
      );
      const wrapper = render();
      await flushPromises();
      expect(screen(wrapper).metrics.map(item => item.value)).toEqual([
        12,
        3,
        '01:02',
        '—',
      ]);
      expect(
        wrapper
          .findAllComponents(VisualStatusBadge)
          .map(item => item.props('label'))
      ).toEqual(['12', '7', '3', '—', '—']);
      expect(screen(wrapper).metrics[0].detail).toContain('2026-11-01');
    }
  );

  it('applies dates through the existing native endpoint and retains disabled truthful export status', async () => {
    const wrapper = render();
    await flushPromises();
    await wrapper.find('[data-report-from]').setValue('2026-12-01');
    await wrapper.find('[data-report-to]').setValue('2026-12-04');
    await wrapper.find('form').trigger('submit');
    await flushPromises();
    expect(API.reportSummary).toHaveBeenLastCalledWith('1', {
      from: '2026-12-01',
      to: '2026-12-04',
    });
    expect(
      wrapper.find('button[type="button"]').attributes('disabled')
    ).toBeDefined();
    expect(wrapper.text()).toContain(
      'Exportação deste resumo ainda indisponível'
    );
  });

  it.each([
    ['2026-12-04', '2026-12-01'],
    ['2024-01-01', '2026-12-04'],
    ['2026-12-01', ''],
    ['', '2026-12-04'],
  ])(
    'does not submit the unsupported date range %s / %s',
    async (start, end) => {
      const wrapper = render();
      await flushPromises();
      await wrapper.find('[data-report-from]').setValue(start);
      await wrapper.find('[data-report-to]').setValue(end);
      await wrapper.find('form').trigger('submit');
      expect(API.reportSummary).toHaveBeenCalledTimes(1);
      expect(
        wrapper.find('button[type="submit"]').attributes('disabled')
      ).toBeDefined();
      expect(wrapper.find('[role="alert"]').text()).toContain('366 dias');
    }
  );

  it('clears the prior profile observations immediately and reauthorizes before accepting new data', async () => {
    let reject;
    API.reportSummary.mockResolvedValueOnce(response({ offered_count: 98 }));
    const wrapper = render();
    await flushPromises();
    API.reportSummary.mockImplementationOnce(
      () =>
        new Promise((resolve, fail) => {
          reject = fail;
        })
    );
    mocks.user.value.accounts[0].custom_role_id = 8;
    await flushPromises();
    expect(screen(wrapper).metrics[0].value).toBe('—');
    expect(wrapper.get('[aria-busy]').attributes('aria-busy')).toBe('true');
    expect(API.reportSummary).toHaveBeenCalledTimes(2);
    reject({ response: { status: 401 } });
    await flushPromises();
    expect(screen(wrapper).metrics[0].value).toBe('—');
    expect(screen(wrapper).status.tone).toBe('ruby');
    expect(wrapper.get('[aria-busy]').attributes('aria-busy')).toBe('false');
    expect(API.reportSummary).toHaveBeenCalledTimes(2);
  });

  it('ignores a late result from a previous account after switching', async () => {
    let finish;
    API.reportSummary.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    API.reportSummary.mockResolvedValueOnce(
      response({ offered_count: 7 }, '2')
    );
    const wrapper = render();
    mocks.route.params.accountId = '2';
    await flushPromises();
    finish(response({ offered_count: 999 }));
    await flushPromises();
    expect(API.reportSummary).toHaveBeenLastCalledWith('2', {});
    expect(screen(wrapper).metrics[0].value).toBe(7);
  });

  it('clears data on logout without starting an anonymous report request', async () => {
    API.reportSummary.mockResolvedValueOnce(response({ offered_count: 8 }));
    const wrapper = render();
    await flushPromises();
    mocks.user.value = null;
    await flushPromises();
    expect(screen(wrapper).metrics[0].value).toBe('—');
    expect(screen(wrapper).status.tone).toBe('ruby');
    expect(API.reportSummary).toHaveBeenCalledTimes(1);
  });

  it('rejects a response identified as another account', async () => {
    API.reportSummary.mockResolvedValueOnce(
      response({ offered_count: 999 }, '2')
    );
    const wrapper = render();
    await flushPromises();
    expect(screen(wrapper).metrics[0].value).toBe('—');
    expect(screen(wrapper).status.tone).toBe('ruby');
  });

  it('does not reload access on a presence-only update', async () => {
    const wrapper = render();
    await flushPromises();
    mocks.user.value.accounts[0].availability_status = 'online';
    await flushPromises();
    expect(API.reportSummary).toHaveBeenCalledTimes(1);
    expect(screen(wrapper).status.tone).toBe('blue');
  });
});
