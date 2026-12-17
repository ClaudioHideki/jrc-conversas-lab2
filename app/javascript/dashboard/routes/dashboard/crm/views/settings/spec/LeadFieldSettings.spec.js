import { flushPromises, mount } from '@vue/test-utils';
import { createStore } from 'vuex';
import leadFieldsAPI from 'dashboard/api/crm/leadFields';
import LeadFieldSettings from '../LeadFieldSettings.vue';

vi.mock('dashboard/api/crm/leadFields', () => ({
  default: { get: vi.fn(), update: vi.fn() },
}));

const render = (canEdit = true) =>
  mount(LeadFieldSettings, {
    props: { accountId: '1', canEdit },
    global: { plugins: [createStore({})] },
  });

it('loads, cancels and saves definitions for the selected account', async () => {
  leadFieldsAPI.get.mockResolvedValue({ data: { fields: ['Região'] } });
  leadFieldsAPI.update.mockResolvedValue({
    data: { fields: ['Região', 'Turno'] },
  });
  const wrapper = render();
  await flushPromises();
  expect(leadFieldsAPI.get).toHaveBeenCalledWith('1');
  await wrapper.get('input').setValue('Rascunho');
  await wrapper
    .findAll('button')
    .find(button => button.text() === 'Cancel changes')
    .trigger('click');
  expect(wrapper.get('input').element.value).toBe('Região');
  await wrapper
    .findAll('button')
    .find(button => button.text() === 'Add a field')
    .trigger('click');
  await wrapper.findAll('input')[1].setValue(' Turno ');
  await wrapper.get('form').trigger('submit');
  await flushPromises();
  expect(leadFieldsAPI.update).toHaveBeenCalledWith('1', ['Região', 'Turno']);
  expect(wrapper.get('[role="status"]').text()).toBe('Lead fields saved.');
  wrapper.unmount();
});

it('shows saved definitions to a non-admin without exposing editing controls', async () => {
  leadFieldsAPI.get.mockResolvedValue({ data: { fields: ['Região'] } });
  const wrapper = render(false);
  await flushPromises();
  expect(wrapper.text()).toContain('Região');
  expect(wrapper.find('input').exists()).toBe(false);
  expect(wrapper.find('button[type="submit"]').exists()).toBe(false);
  wrapper.unmount();
});
