export const ui = {
  panel: 'min-w-0 overflow-hidden rounded-xl border border-n-weak bg-n-solid-2',
  panelHeader:
    'flex flex-wrap items-center justify-between gap-3 border-b border-n-weak bg-n-blue-3 px-4 py-3',
  primary:
    'inline-flex min-h-9 items-center justify-center gap-2 rounded-lg border border-transparent bg-n-brand px-4 py-2 text-sm font-semibold text-white disabled:cursor-not-allowed disabled:opacity-60',
  secondary:
    'inline-flex min-h-9 items-center justify-center gap-2 rounded-lg border border-n-blue-7 bg-n-solid-2 px-3 py-1.5 text-sm font-semibold text-n-blue-11 disabled:cursor-not-allowed disabled:opacity-60',
  input:
    'min-h-9 w-full min-w-0 rounded-lg border border-n-strong bg-n-solid-2 px-3 py-1.5 text-sm text-n-slate-12',
  label: 'flex min-w-0 flex-col gap-1 text-sm font-medium text-n-slate-12',
  tableWrap: 'min-w-0 overflow-x-auto rounded-xl border border-n-weak',
  table: 'w-full min-w-[600px] border-collapse text-left text-sm',
  th: 'whitespace-nowrap bg-n-blue-3 px-3 py-2 text-xs font-semibold text-n-slate-12',
  td: 'border-t border-n-weak px-3 py-2 text-n-slate-12',
  note: 'flex items-start gap-2 rounded-lg border border-n-blue-6 bg-n-blue-2 px-3 py-2 text-xs leading-relaxed text-n-slate-12',
  tabs: 'inline-flex max-w-full flex-wrap gap-1 rounded-lg border border-n-weak bg-n-slate-2 p-1',
  tab: active =>
    `rounded-md px-4 py-1.5 text-xs font-semibold transition-colors ${
      active
        ? 'bg-n-brand text-white shadow-sm'
        : 'text-n-slate-11 hover:bg-n-blue-3 hover:text-n-blue-11'
    }`,
  row: selected =>
    selected ? 'bg-n-blue-3' : 'bg-n-solid-2 hover:bg-n-blue-2',
};

export const sameId = (first, second) =>
  first !== null &&
  first !== undefined &&
  second !== null &&
  second !== undefined &&
  String(first) === String(second);

export const initials = name =>
  (name || '')
    .trim()
    .split(/\s+/)
    .filter(Boolean)
    .map(part => part[0])
    .slice(0, 2)
    .join('')
    .toLocaleUpperCase();

export const teamScopes = (data, id) =>
  (data.team_scopes || []).filter(
    scope => scope.active && sameId(scope.team_id, id)
  );

export const companyUnits = (data, id) =>
  (data.business_units || []).filter(unit => sameId(unit.company_id, id));

export const companyTeams = (data, id) => {
  const ids = (data.team_scopes || [])
    .filter(
      scope =>
        scope.active &&
        (scope.scope === 'GROUP' || sameId(scope.company_id, id))
    )
    .map(scope => scope.team_id);
  return (data.teams || []).filter(team =>
    ids.some(teamId => sameId(teamId, team.id))
  );
};

export const unitTeams = (data, id) => {
  const unit = (data.business_units || []).find(item => sameId(item.id, id));
  if (!unit) return [];
  const ids = (data.team_scopes || [])
    .filter(
      scope =>
        scope.active &&
        (scope.scope === 'GROUP' ||
          (scope.scope === 'COMPANY' &&
            sameId(scope.company_id, unit.company_id)) ||
          (scope.scope === 'BUSINESS_UNIT' &&
            sameId(scope.business_unit_id, id)))
    )
    .map(scope => scope.team_id);
  return (data.teams || []).filter(team =>
    ids.some(teamId => sameId(teamId, team.id))
  );
};

export const scopeLabel = (scope, t) => {
  if (scope.scope === 'GROUP') return t('CRM.ORGANIZATION.SCOPE_GROUP');
  if (scope.scope === 'COMPANY')
    return scope.company_name || String(scope.company_id);
  return [
    scope.company_name,
    scope.business_unit_name || scope.business_unit_id,
  ]
    .filter(Boolean)
    .join(' · ');
};
