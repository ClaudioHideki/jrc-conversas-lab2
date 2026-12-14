# Recording-policy criteria combination

Status: business rule approved by the user on 2026-12-14. Full criteria implementation and native acceptance remain pending.

The account and operational unit are mandatory boundaries. All populated categories (queue, IVR, extension, team and call type) must match: AND between categories. Within one category, any selected value may match: OR between its values. An empty category imposes no additional restriction. No additional criteria means the entire authorized unit, requiring explicit confirmation from its authorized configuration administrator.

The UI must summarize the effective conjunction and disjunction, unit and breadth before saving. Validation must reject unauthorized or foreign identifiers and real priority/conflict ambiguities rather than guessing a supplier contract or applying a rule to another unit. Existing priorities, immutable review/audit and account isolation remain authoritative.

The current unit/selected-queues draft is reused. The candidate adds per-write whole-unit consent, truthful persistence and an OR summary for selected native queues. It does not yet implement all five categories or a multi-policy conflict engine. No PABX command or external homologation is implied.
