# Profile Database Tests
## Purpose and Scope
Verify [schema](../../Sources/PDKDesignDatabaseSchema/ProfileRetention/DESIGN.md) and
[runtime](../../Sources/PDKDesignDatabaseRuntimeAdapter/ProfileRetention/DESIGN.md). No children.
## Responsibilities and Boundaries
Own per-test native sources and SQLite backing; use public Database/DesignDatabaseRuntime only.
## Related Designs
| Design | Relationship | Contract Used | Summary | Cautions |
|---|---|---|---|---|
| [Package](../../DESIGN.md) | parent | Native integration boundary | Locates the dedicated test target | No numerical or platform-general claim |
| [Profile schema](../../Sources/PDKDesignDatabaseSchema/ProfileRetention/DESIGN.md) | depends on | Canonical claim persistence | Owns payload and descriptor assertions | Stored claims remain untrusted |
| [Profile runtime](../../Sources/PDKDesignDatabaseRuntimeAdapter/ProfileRetention/DESIGN.md) | depends on | Exact ingestion, snapshot and replay | Owns persistent behavioral assertions | Use public prepared database runtime |
## Architecture
```text
real SPICE admission -> immutable DB candidate -> close/reopen -> exact claim -> fresh admission
```
## Contracts and Invariants
Distinct temporary roots/backing isolate tests. Root executes builds/tests with timeout after source freeze.
## Verification and Change Impact
Canonical payload/descriptor/bindings, persistent reopening and source drift must be behavioral assertions.
