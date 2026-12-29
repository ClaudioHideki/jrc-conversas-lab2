const destinations = { R: 'ramal', U: 'ura', A: 'audio', T: 'time', Q: 'fila' };
export const resources = {
  queues: ['Filas', 'Relatório de filas', 'Monitor'],
  numbers: ['Números virtuais', 'Relatório de DIDs'],
  audio: ['Áudios', 'Síntese de voz', 'Categorias de áudio'],
  extensions: ['Ramais', 'PINs', 'Lista de bloqueio', 'Monitor'],
  hours: [
    'Expediente',
    'Regras de horário',
    'Horários personalizados',
    'Grupos de horários',
    'Destino padrão',
  ],
  ivr: ['URA', 'Satisfação'],
};
export function visibleInput(key, form, fields = {}) {
  const parts = key.match(/^(destino(?:_out)?)_(ramal|ura|audio|time|fila)$/);
  if (parts) return destinations[form[parts[1]]] === parts[2];
  if (key === 'arquivo' && fields[key] === 'file') return form.type === 'csv';
  if (key === 'numeros') return form.type !== 'csv';
  return true;
}
export function serialize(fields, form) {
  const result = {};
  Object.entries(fields).forEach(([key, kind]) => {
    const value = form[key];
    if (!visibleInput(key, form, fields) || value == null || value === '')
      return;
    if (kind === 'array') result[key] = value.split(/[,\n]/).map(x => x.trim());
    else if (kind === 'object') {
      const pairs = value.split(/[,\n]/).map(x => x.trim().split('='));
      if (
        pairs.some(
          pair => pair.length !== 2 || !pair.every(x => /^\d+$/.test(x))
        ) ||
        new Set(pairs.map(pair => pair[0])).size !== pairs.length
      )
        throw new Error('order');
      result[key] = Object.fromEntries(pairs);
    } else result[key] = value;
  });
  return result;
}
export function inputType(kind) {
  return (
    {
      private: 'password',
      integer: 'number',
      number: 'number',
      date: 'date',
      time: 'time',
    }[kind] || 'text'
  );
}
