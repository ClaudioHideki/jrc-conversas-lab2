import { describe, expect, it, vi } from 'vitest';
import { mount } from '@vue/test-utils';
import TeamQueueSummary from './TeamQueueSummary.vue';

vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));

const mountSummary = props =>
  mount(TeamQueueSummary, {
    props: { resource: 'teams', record: {}, canConfigure: true, ...props },
  });

describe('native team and queue summary boundaries', () => {
  it('shows only explicit queue-link counts with current administration authority', async () => {
    const wrapper = mountSummary({
      record: { linked_queue_count: 3, native_member_count: 7 },
      canManageSupervision: true,
    });
    expect(
      wrapper.get('[data-summary-field="linked_queue_count"]').text()
    ).toBe('3');
    await wrapper.setProps({ canManageSupervision: false });
    expect(
      wrapper.find('[data-summary-field="linked_queue_count"]').exists()
    ).toBe(false);
  });
  it('labels native roster members without presenting them as eligible agents or linked queues', () => {
    const wrapper = mountSummary({
      record: { native_member_count: 4 },
      canManageTeams: true,
    });
    expect(
      wrapper.get('[data-summary-field="native_member_count"]').text()
    ).toBe('4');
    expect(wrapper.text()).toContain('JRC_CONTACT_CENTER.ADMIN.TEAM_MEMBERS');
    expect(wrapper.text()).not.toContain('ELIGIBLE');
    expect(
      wrapper.find('[data-summary-field="local_participation_count"]').exists()
    ).toBe(false);
    expect(
      wrapper.find('[data-summary-field="linked_queue_count"]').exists()
    ).toBe(false);
  });

  it('shows real supervision independently of native roster-management authority and escapes the name', () => {
    const wrapper = mountSummary({
      record: {
        native_member_count: 20,
        primary_supervisor: 'SYNTHETIC <private-name>',
        additional_supervisor_count: 2,
      },
      canManageSupervision: true,
    });
    expect(
      wrapper.get('[data-summary-field="primary_supervisor"]').text()
    ).toBe('SYNTHETIC <private-name>');
    expect(
      wrapper.get('[data-summary-field="additional_supervisor_count"]').text()
    ).toBe('2');
    expect(
      wrapper.find('[data-summary-field="native_member_count"]').exists()
    ).toBe(false);
    expect(wrapper.find('private-name').exists()).toBe(false);
  });

  it('keeps confirmed zero counts distinct from unavailable summary fields', () => {
    const wrapper = mountSummary({
      record: {
        native_member_count: 0,
        primary_supervisor: null,
        additional_supervisor_count: 0,
      },
      canManageTeams: true,
      canManageSupervision: true,
    });
    expect(
      wrapper.get('[data-summary-field="native_member_count"]').text()
    ).toBe('0');
    expect(
      wrapper.get('[data-summary-field="additional_supervisor_count"]').text()
    ).toBe('0');
    expect(
      wrapper.get('[data-summary-field="primary_supervisor"]').text()
    ).toBe('JRC_CONTACT_CENTER.TEAM_SUPERVISION.NONE');
  });

  it.each([undefined, null, -1, '0', 1.5])(
    'does not substitute zero for unavailable or malformed count %s',
    value => {
      const wrapper = mountSummary({
        record: {
          native_member_count: value,
          additional_supervisor_count: value,
          primary_supervisor: 'SYNTHETIC private name',
        },
        canManageTeams: true,
        canManageSupervision: true,
      });
      expect(wrapper.find('dl').exists()).toBe(false);
      expect(wrapper.text()).not.toContain('SYNTHETIC private name');
    }
  );

  it('shows queue participation and supervision as separate local assignments', () => {
    const wrapper = mountSummary({
      resource: 'queues',
      record: {
        local_participation_count: 0,
        local_supervision_count: 3,
        native_member_count: 20,
      },
      canManageTeams: true,
    });
    expect(
      wrapper.get('[data-summary-field="local_participation_count"]').text()
    ).toBe('0');
    expect(
      wrapper.get('[data-summary-field="local_supervision_count"]').text()
    ).toBe('3');
    expect(wrapper.text()).toContain(
      'JRC_CONTACT_CENTER.NATIVE_PABX.MEMBERSHIPS'
    );
    expect(
      wrapper.find('[data-summary-field="native_member_count"]').exists()
    ).toBe(false);
  });

  it('withdraws supervisory metadata immediately when current authority is removed', async () => {
    const wrapper = mountSummary({
      record: {
        native_member_count: 2,
        primary_supervisor: 'SYNTHETIC private supervisor',
        additional_supervisor_count: 1,
      },
      canManageTeams: true,
      canManageSupervision: true,
    });
    await wrapper.setProps({ canManageSupervision: false });
    expect(wrapper.text()).not.toContain('SYNTHETIC private supervisor');
    expect(
      wrapper
        .find('[data-summary-field="additional_supervisor_count"]')
        .exists()
    ).toBe(false);
    expect(
      wrapper.get('[data-summary-field="native_member_count"]').text()
    ).toBe('2');
  });

  it.each(['teams', 'queues'])(
    'does not expose cached %s counts to a view-only actor',
    resource => {
      const wrapper = mountSummary({
        resource,
        record: {
          native_member_count: 10,
          primary_supervisor: 'SYNTHETIC private supervisor',
          additional_supervisor_count: 1,
          local_participation_count: 4,
          local_supervision_count: 2,
        },
        canConfigure: false,
        canManageTeams: true,
        canManageSupervision: true,
      });
      expect(wrapper.find('dl').exists()).toBe(false);
      expect(wrapper.text()).toBe('');
    }
  );
});
