import { describe, expect, it } from 'vitest';
import { parseIvrDraft } from './ivrDraft';
import { createIvrTemplate, IVR_TEMPLATE_KEYS } from './ivrTemplates';

describe('local IVR structural templates', () => {
  it.each(IVR_TEMPLATE_KEYS)(
    'creates an editable %s structure without permissions or operational references',
    kind => {
      const graph = createIvrTemplate(kind);
      expect(parseIvrDraft(JSON.stringify(graph))).toEqual(graph);
      expect(graph.nodes.some(node => node.id === graph.start)).toBe(true);
      expect(
        graph.nodes.filter(node => node.type === 'queue')
      ).not.toHaveLength(0);
      graph.nodes.forEach(node => {
        if (node.type === 'queue') expect(node.queue_id).toBe('');
        if (node.type === 'calendar')
          expect(node.calendar_reference).toBeNull();
        expect(node).not.toHaveProperty('audio_reference');
      });
      expect(graph).not.toHaveProperty('account_id');
      expect(graph).not.toHaveProperty('unit_id');
      expect(graph).not.toHaveProperty('status');
      const second = createIvrTemplate(kind);
      graph.nodes[0].id = 'edited';
      expect(second.nodes[0].id).not.toBe('edited');
    }
  );

  it('leaves menu times and attempts unset and makes every logical branch resolvable', () => {
    const graph = createIvrTemplate('menu');
    const menu = graph.nodes[0];
    expect(menu.timeout_seconds).toBe('');
    expect(menu.max_attempts).toBe('');
    const ids = graph.nodes.map(node => node.id);
    [
      menu.on_timeout,
      menu.on_invalid,
      ...menu.options.map(row => row.target),
    ].forEach(id => expect(ids).toContain(id));
    expect(new Set(menu.options.map(row => row.digit)).size).toBe(2);
  });

  it('rejects an unknown model instead of substituting an unrelated flow', () => {
    expect(() => createIvrTemplate('unknown')).toThrow('invalid_ivr_template');
  });
});
