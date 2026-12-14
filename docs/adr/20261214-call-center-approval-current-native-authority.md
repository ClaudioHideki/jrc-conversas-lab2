# Current native authority for Call Center configuration approvals

Status: candidate, not deployed; native validation required.

The Central's own decision permission is necessary but does not grant Call Center approval authority. Both the actor (including a delegate) and the represented principal must retain the independent native approval permission and current account, organizational and source visibility. Every decision type and replay is checked; no administrative fallback or automatic grant is introduced.

Eligibility accepts the trusted source snapshot or native request as an optional argument and derives its resource identifier. The existing plan, decision-options and decision paths supply this source. Existing catalogs retain their original eligibility behavior. Only the two new Call Center configuration origins use the identifier to revalidate the exact persisted source and its native audit boundary. Policy validation without a specific source still requires explicit native approval and audit authority.

The existing immutable plan, historical snapshots, quorum, delegation, locking and idempotency rules remain authoritative. A revoked source right must remove UI choices and reject API decisions without changing history or operational configurations. No provider command is emitted.

Acceptance requires native direct and delegated revocation regressions, all four decision types, existing Central core/concurrency/API tests and the affected frontend tests on the new SHA.
