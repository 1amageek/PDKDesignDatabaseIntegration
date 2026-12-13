# PDK Database Runtime

## Purpose and Scope
Parent: [Package](../../DESIGN.md). Child: [Profile retention](ProfileRetention/DESIGN.md).
Compose native schemas with fixed DesignDatabase public runtime contracts.
## Responsibilities and Boundaries
Validate and materialize immutable domain payloads; storage/publication is DesignDatabase-owned.
## Related Designs
| Design | Relationship | Contract Used | Summary | Cautions |
|---|---|---|---|---|
| [Package](../../DESIGN.md) | parent | Host runtime boundary | Defines package composition | Storage remains database-owned |
| [Profile retention](ProfileRetention/DESIGN.md) | child | Ingestion, reading and replay | Owns independent profile runtime paths | Host explicitly registers its contribution |
| [Schema](../PDKDesignDatabaseSchema/DESIGN.md) | depends on | Canonical payloads | Supplies immutable domain documents | No admission from serialized data |
| [Database](../../../../Foundation/DesignDatabase/DESIGN.md) | depends on | Runtime contributions and exact snapshots | Owns publication and exact read lifetime | Public API only |
## Architecture
```text
domain adapter -> validated capsule -> immutable writes -> exact snapshot
```
## Contracts and Invariants
Existing process contribution remains v1. Independent profile contribution adds its own unique entity.

Both readers enter the public Runtime snapshot read scope before deciding that a
facet is absent. A closed snapshot fails even when it has no domain facet. The
authenticated handle owns read admission; existing snapshot lifetime and grants
are DesignDatabase contracts rather than a new domain authorization policy.
`PDKDatabaseReadBudget` owns page/fetch and assembled-document byte limits. Its
default document limit preserves the existing 4,096 canonical 64-KiB page profile;
callers can select a smaller or larger positive representable limit. Readers check
returned payload totals before retaining pages and declared document bytes before
reserving the assembly buffer. Exact facet-root, contiguous-page, byte-count and
canonical-codec checks remain required. No persisted schema identity changes.

```text
authenticated exact snapshot -> live read scope -> facet presence
    -> bounded returned pages -> bounded assembly -> root/canonical checks -> state
closed scope / excess bytes / corrupt metadata -> explicit failure
```

## State, Ownership, and Lifecycle
Readers retain immutable returned pages only within their caller-owned snapshot
operation and own one assembly buffer for codec input. They do not close the
snapshot or provider. Byte accounting is operation-local and uses no shared
mutable state. Framework row decoding precedes the integration's returned-page
check; this contract does not claim allocation admission inside framework decoding.

## Failure, Concurrency, and Constraints
Page and byte exhaustion are typed domain read failures. No partial document,
default state or latest revision substitutes for a failed exact read. Host-only
readers preserve their common Sendable contract; no target-conditioned isolation
is introduced.
## Verification and Change Impact
Existing runtime test verifies process candidate/rejection. [Profile tests](../../Tests/PDKDatabaseProfileTests/DESIGN.md)
own the child component's persistent reopen/re-admission proof.
Process tests also exercise actual public SQLite publication, exact snapshots,
current retention/reopen, closed absent-facet refusal and corrupt/over-budget
document refusal. These native host proofs are not production qualification.
