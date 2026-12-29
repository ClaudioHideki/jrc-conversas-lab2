import { reactive } from 'vue';
import { afterEach, expect, it, vi } from 'vitest';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import API from 'dashboard/api/jrcContactCenter';
import PabxRoutingDesk from './PabxRoutingDesk.vue';

vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { pabxEntries: vi.fn() },
}));
vi.mock('vue-i18n', () => ({
  useI18n: () => ({ t: (key, args) => args?.name || key }),
}));
enableAutoUnmount(afterEach);
const originalModal = HTMLDialogElement.prototype.showModal;
afterEach(() => {
  HTMLDialogElement.prototype.showModal = originalModal;
});

const mountDesk = async resource => {
  const flow = reactive({
    units: [{ id: 4, name: 'Synthetic' }],
    unit: 4,
    draft: {},
    load: vi.fn(),
    edit: vi.fn(),
    submit: vi.fn(),
    options: {
      choices: {
        numbers: [{ id: 1, name: 'Masked', external_id: '50' }],
        ivr: [],
        audio: [],
        hours: [
          {
            id: 7,
            external_id: '7',
            name: 'Morning',
            routing_catalog: 'times',
          },
        ],
        custom: [
          {
            id: 7,
            external_id: '7',
            name: 'Old',
            routing_catalog: 'custom_groups',
          },
        ],
      },
    },
  });
  API.pabxEntries.mockResolvedValue({
    data: {
      state: 'ok',
      account_id: 1,
      unit_id: 4,
      observed_at: '2026-12-23T10:00:00Z',
      items: [],
      directories: {
        times: {
          state: 'ok',
          items: [
            { id: '7', name: 'Morning', configured: true },
            { id: '8', name: 'Evening', configured: false },
          ],
        },
        custom_groups: {
          state: 'ok',
          items: [{ id: '7', name: 'Weekend', configured: false }],
        },
      },
    },
  });
  const page = mount(PabxRoutingDesk, {
    props: { accountId: 1, resource, flow },
  });
  HTMLDialogElement.prototype.showModal = vi.fn();
  await flushPromises();
  return page;
};

it('shows exact authorized hours and disables mismatched groups in number routing', async () => {
  const page = await mountDesk('numbers');
  expect(page.find('[data-number-edit]').exists()).toBe(false);
  await page.get('[data-show-local]').trigger('click');
  await page.get('[data-number-edit]').trigger('click');
  await page.get('[data-destination]').setValue('hours');
  expect(page.get('[data-target] option[value="7"]').text()).toContain(
    'Morning'
  );
  expect(page.get('[data-target]').text()).toContain('Evening');
  await page.get('[data-destination]').setValue('custom');
  expect(page.get('[data-target]').text()).not.toContain('Old');
  expect(page.get('[data-target]').text()).toContain('Weekend');
  expect(page.find('[data-target] option:not([disabled])').exists()).toBe(
    false
  );
});

it('offers approved IVR schedules and marks pending options as unavailable', async () => {
  const page = await mountDesk('ivr');
  await page.get('[data-publish-open]').trigger('click');
  await flushPromises();
  const hours = page.get('select[aria-label*="hours"]');
  expect(hours.get('option[value="7"]').text()).toContain('Morning');
  expect(
    hours
      .findAll('option[disabled]')
      .some(option => option.text().includes('Evening'))
  ).toBe(true);
  expect(hours.text()).not.toContain('Weekend');
});

it('shows the saved DID and route type without choosing a schedule or submitting the number', async () => {
  const page = await mountDesk('numbers');
  const flow = page.props('flow');
  flow.options.choices.numbers = [
    { id: 1, name: '08000001234', external_id: '50', via: 'T' },
  ];
  await flushPromises();
  expect(page.find('[data-resource-row]').exists()).toBe(false);
  await page.get('[data-show-local]').trigger('click');
  expect(page.get('[data-resource-row]').text()).toContain('08000001234');
  await page.get('[data-number-edit]').trigger('click');
  expect(page.findAll('dialog input').map(el => el.element.value)).toContain(
    'JRC_CONTACT_CENTER.NUMBER_DESK.hours'
  );
  expect(flow.draft).toEqual({
    source: 1,
    destination: '',
    target: '',
    name: '',
  });
  expect(flow.submit).not.toHaveBeenCalled();
});
