# PDK Database Schema

## Purpose and Scope
Parent: [Package](../../DESIGN.md). Own native canonical PDK documents and immutable plans.
Child: [Profile retention](ProfileRetention/DESIGN.md). Existing process-v1 sources retain their contracts.
## Responsibilities and Boundaries
Domain schema owns payload meaning; DesignDatabase owns publication and storage.
## Related Designs
| Design | Relationship | Contract Used | Summary | Cautions |
|---|---|---|---|---|
| [Package](../../DESIGN.md) | parent | Host schema boundary | Defines package composition | Portable PDK values remain independent |
| [Profile retention](ProfileRetention/DESIGN.md) | child | Profile document and plan | Owns independent profile persistence | Preserve process-v1 contracts |
| [Runtime](../PDKDesignDatabaseRuntimeAdapter/DESIGN.md) | used by | Canonical documents/plans | Materializes schema-owned payloads | Decode does not grant admission |
| [Profile values](../../../../Foundation/PDKKit/Sources/PDKCore/Profile/DESIGN.md) | depends on | Checked claims | Supplies canonical domain identity | Preserve exact reference descriptors |
## Architecture
```text
process-v1 -> existing pages/plans
profile-v1 -> independent profile pages/plans
```
## Contracts and Invariants
Process-v1 all-assets semantics and persisted entity/field/directory identities remain unchanged.
Profile semantics belong to the child, with independent schema and facet identities.
## Verification and Change Impact
Existing schema tests retain process proof. [Profile tests](../../Tests/PDKDatabaseProfileTests/DESIGN.md)
own the child component's canonical payload proof.
