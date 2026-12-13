# Profile Retention Runtime

## Purpose and Scope
Parent: [Runtime](../DESIGN.md). No children. Own admitted ingestion, profile runtime contribution,
exact snapshot reading and fresh replay. This is a host-only public API integration.
## Responsibilities and Boundaries
The ingester requires actual AdmittedPDKProfile and exact selected PDKProfileSource bindings before compiling a plan.
It refuses missing/extra/duplicate/conflicting bindings and unsupported output references.
Public mutation validation checks canonical untrusted state; it is not a global public-submit admission gate.
## Related Designs
| Design | Relationship | Contract Used | Summary | Cautions |
|---|---|---|---|---|
| [Runtime](../DESIGN.md) | parent | Native runtime boundary | Composes independent domain contributions | Host controls registration |
| [Schema](../../PDKDesignDatabaseSchema/ProfileRetention/DESIGN.md) | depends on | Independent canonical document/pages | Supplies retained claim persistence | Preserve process-v1 identity |
| [Admission](../../../../../Foundation/PDKKit/Sources/PDKProfileAdmission/Admission/DESIGN.md) | depends on | admit(request,resources:) | Supplies actual fresh admitted owners | Caller owns matching budget/deadline and close |
| [Database](../../../../../Foundation/DesignDatabase/DESIGN.md) | depends on | Contribution, immutable capsule, exact snapshots | Owns persistent publication and reopening | Public Database facade; no private bypass |
| [Profile tests](../../../Tests/PDKDatabaseProfileTests/DESIGN.md) | used by | Persistent reopen and exact replay | Owns behavioral runtime proof | Native host evidence only |
## Architecture
```text
admitted owner + exact closure -> ingester -> existing plan/submit
stored pages at exact revision -> checked claim -> exact availability -> admit -> matchesExactly -> admitted owner
```
## Contracts and Invariants
Independent contribution registers only new profile entity/facet/schema. It composes beside existing process contribution.
The host explicitly adds `PDKDatabaseProfileRuntimeAdapter.contribution()` beside
`PDKDesignDatabaseRuntimeAdapter.contribution()`; neither silently registers the other.
Contribution ID is `lsi.pdk-profile-database`. New schema/page identities have no
compatibility shim for old profile plans because no prior profile schema existed.
Materialization restores validated bytes without repeating admission or external I/O. Physical write identity is content-addressed.
Reader selects only exact snapshot facet root, verifies contiguous bounded pages, metadata/bytes/digest and canonical encoding.
Reader returns claim with snapshot revision/root; it never reconstructs an admitted token.
The public retained value can be constructed by callers. Its revision/root fields
are data, not an authenticated database proof. The host must obtain it from the
requested authenticated exact snapshot and compare database/revision/facet/lock
scope before replay; the replayer does not independently authorize that scope.
Replay requires explicit definition/manifest bindings equal to retained references, supplied availability and actual shared resources.
Fresh admission and full Core matchesExactly must succeed before returning the actual retained AdmittedPDKProfile.
## State, Ownership, and Lifecycle
Reader/replay do not close caller snapshot/resources. Returned admitted owner retains captures and claim owners.
Prepared mutations own immutable pages. No callbacks or I/O occur under locks; production state is immutable.
## Failure, Concurrency, and Constraints
Page count/fetch/document bounds belong to database read policy; PDK admission has its distinct supplied owner.
The [Runtime owner](../DESIGN.md#contracts-and-invariants) defines the caller byte
budget and live snapshot admission shared with process reads. Profile reads also
retain their existing canonical profile document maximum.
Canonical JSON encoding's output limit is checked after encoding; this is not a
cooperative allocation-admission guarantee. That existing document boundary is
separate from source/parser accounting and host numerical limits.
Typed replay and intake failures preserve lower causes. No default roots or current/latest revision substitutes are selected.
## Verification and Change Impact
[Profile tests](../../../Tests/PDKDatabaseProfileTests/DESIGN.md) own actual SQLite close/reopen and exact replay/include drift refusal,
input descriptor/binding negatives and existing in-memory process regression. No numerical or qualification claim is made.
Public interfaces are `PDKDatabaseProfileIngesting.compile(admitted:sourceBindings:...resources:)`,
`PDKDatabaseProfileReading.readProfile(from:budget:)`, and
`PDKDatabaseProfileReplaying.replay(_:request:resources:)`. Ingestion uses the
existing exact plan scope values; reader returns revision/root/state; replay returns
the actual admitted owner. Runtime requires PDKProfileAdmission; dedicated fixtures
also require PDKDiscovery, PDKSourceCapture and PDKSpiceProfileInspection.

Host registration, revision/root/lock authentication and execution resume are owned
by [ProfileExecution](../../../../../Platform/Xcircuite/Sources/Xcircuite/ProfileExecution/DESIGN.md).
This clarification does not change the implemented schema/runtime API or invalidate
its SQLite reopen/replay evidence. Host registration, authenticated exact-scope
replay and resume are implemented and behaviorally verified by the linked Host
owner and its dedicated `ProfileExecutionTests` product. This component does not
authenticate a caller-created retained value on behalf of that Host.
