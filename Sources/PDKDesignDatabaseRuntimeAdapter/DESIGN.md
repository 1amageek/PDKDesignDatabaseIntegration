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
| [Database](../../../DesignDatabase/DESIGN.md) | depends on | Runtime contributions and exact snapshots | Owns publication and exact read lifetime | Public API only |
## Architecture
```text
domain adapter -> validated capsule -> immutable writes -> exact snapshot
```
## Contracts and Invariants
Existing process contribution remains v1. Independent profile contribution adds its own unique entity.
## Verification and Change Impact
Existing runtime test verifies process candidate/rejection. [Profile tests](../../Tests/PDKDatabaseProfileTests/DESIGN.md)
own the child component's persistent reopen/re-admission proof.
