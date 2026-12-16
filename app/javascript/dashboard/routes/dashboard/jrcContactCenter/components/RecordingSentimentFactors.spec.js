import { afterEach, describe, expect, it } from 'vitest';
import { enableAutoUnmount, mount } from '@vue/test-utils';
import { createI18n } from 'vue-i18n';
import RecordingSentimentFactors from './RecordingSentimentFactors.vue';

enableAutoUnmount(afterEach);

describe('RecordingSentimentFactors', () => {
  const row = {
    id: 'a'.repeat(64),
    text: 'SYNTHETIC factor',
    impact: 'positivo',
  };
  const render = value =>
    mount(RecordingSentimentFactors, {
      props: { value },
      global: {
        plugins: [
          createI18n({
            legacy: false,
            locale: 'en',
            missingWarn: false,
            fallbackWarn: false,
            messages: { en: {} },
          }),
        ],
      },
    });
  const factors = items => ({ schema_version: 1, state: 'reported', items });

  it('keeps legacy absence separate from a provider-reported empty set', () => {
    const absent = render(null);
    const empty = render(factors([]));
    expect(absent.attributes('data-factor-state')).toBe('not_reported');
    expect(empty.attributes('data-factor-state')).toBe('empty');
    expect(absent.text()).toContain('NICO_FACTORS_NOT_REPORTED');
    expect(empty.text()).toContain('NICO_FACTORS_EMPTY');
  });

  it('shows only explicit original estimates with their uncertainty label and without HTML execution', () => {
    const wrapper = render(
      factors([
        { ...row, text: '<img src=x onerror="alert(1)">SYNTHETIC factor' },
      ])
    );
    expect(wrapper.attributes('data-factor-state')).toBe('reported');
    expect(wrapper.get('[data-native-factor-text]').text()).toContain('<img');
    expect(wrapper.find('img').exists()).toBe(false);
    expect(wrapper.get('[data-native-factor-impact]').text()).toContain(
      'FACTOR_POSITIVE'
    );
    expect(wrapper.text()).toContain('NICO_FACTORS_ORIGIN');
  });

  it('does not replace unavailable or malformed metadata with themes or a quality score', () => {
    const wrapper = render({
      schema_version: 1,
      state: 'unavailable',
      items: null,
      nota_final: 100,
      themes: ['SYNTHETIC theme'],
    });
    expect(wrapper.attributes('data-factor-state')).toBe('unavailable');
    expect(wrapper.find('[data-context-native-factors]').exists()).toBe(false);
    expect(wrapper.text()).not.toContain('SYNTHETIC theme');
    expect(wrapper.text()).toContain('NICO_FACTORS_UNAVAILABLE');
  });

  it('rejects malformed rows as a whole instead of displaying a partial valid prefix', () => {
    [
      null,
      { ...row, id: 'foreign-id' },
      { ...row, text: '' },
      { ...row, impact: 'positive' },
    ].forEach(invalid => {
      const wrapper = render(factors([row, invalid]));
      expect(wrapper.attributes('data-factor-state')).toBe('unavailable');
      expect(wrapper.find('[data-native-factor-text]').exists()).toBe(false);
    });
  });

  it('rejects duplicates, oversized lists and unknown schema versions', () => {
    [
      factors([row, row]),
      factors(Array(11).fill(row)),
      { ...factors([row]), schema_version: 2 },
    ].forEach(value => {
      const wrapper = render(value);
      expect(wrapper.attributes('data-factor-state')).toBe('unavailable');
      expect(wrapper.find('[data-context-native-factors]').exists()).toBe(
        false
      );
    });
  });

  it('renders all supported impact labels without treating neutral and unknown as positive', () => {
    const impacts = ['positivo', 'negativo', 'neutro', 'nao_determinado'];
    const wrapper = render(
      factors(
        impacts.map((impact, index) => ({
          ...row,
          id: String(index).repeat(64),
          impact,
        }))
      )
    );
    const labels = wrapper
      .findAll('[data-native-factor-impact]')
      .map(value => value.text());
    expect(labels).toEqual(
      expect.arrayContaining(
        [
          'FACTOR_POSITIVE',
          'FACTOR_NEGATIVE',
          'FACTOR_NEUTRAL',
          'FACTOR_UNKNOWN',
        ].map(value => 'JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.' + value)
      )
    );
    expect(wrapper.findAll('[data-native-factor-text]')).toHaveLength(4);
  });

  it('immediately removes old factors when its authorized source is cleared', async () => {
    const wrapper = render(factors([row]));
    expect(wrapper.get('[data-native-factor-text]').text()).toBe(row.text);
    await wrapper.setProps({ value: null });
    expect(wrapper.find('[data-native-factor-text]').exists()).toBe(false);
    expect(wrapper.attributes('data-factor-state')).toBe('not_reported');
  });

  it('does not present a scalar, invalid absent state or unreported items as a valid estimate', () => {
    [
      { schema_version: 1, state: 'reported', items: false },
      { schema_version: 1, state: 'not_reported', items: [row] },
      {
        schema_version: 1,
        state: 'reported',
        items: [{ ...row, text: 'x'.repeat(601) }],
      },
    ].forEach(value => {
      expect(render(value).attributes('data-factor-state')).toBe('unavailable');
    });
  });
});
