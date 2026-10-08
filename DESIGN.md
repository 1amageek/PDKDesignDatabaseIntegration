# PDKDesignDatabaseIntegration

## Purpose and Scope

Host-only domain schema and runtime integration. Parent: [LSI](../DESIGN.md).
This adoption owns exact package dependencies; existing domain implementation
remains unchanged. SwiftPM target boundaries are listed in [Package.swift](Package.swift).

## Responsibilities and Boundaries

Schema targets own canonical domain state and exact source bindings. Runtime
adapters compose validated state with DesignDatabase's public runtime contracts.
Domain engines own algorithms; DesignDatabase owns storage and publication.

## Related Designs

| Design | Relationship | Contract Used | Cautions |
|---|---|---|---|
| [LSI](../DESIGN.md) | parent | Integration boundary | Host-only dependencies stay outside portable domains |
| [PDKKit](../PDKKit/DESIGN.md) | depends on | Existing public products pinned by Package.swift | Agree with the composing host revision |
| [DesignDatabase](../DesignDatabase/DESIGN.md) | depends on | Exact revision, facets and runtime contribution | Fixed public database API |
| [Xcircuite](../Xcircuite/DESIGN.md) | used by | Schema and runtime adapter products | Resolve exact revisions without overrides |

## Architecture

```text
Domain values + exact source facets -> schema/codec/plan
    -> runtime adapter -> DesignDatabase public runtime -> Xcircuite composition
```

## Contracts and Invariants

[Package.swift](Package.swift) retains immutable revisions shared with the composing
host. PDK identity belongs to [PDKCore](../PDKKit/Sources/PDKCore/Identity/DESIGN.md);
this package retains exact source references without inferring identity from
availability. Existing canonical codecs and source admission own domain state.
PDK input-only database admission does not become producer-output admission.

## Verification and Change Impact

Existing schema/runtime tests own domain behavior. This dependency-only adoption
requires the composing host to build affected products and verify canonical PDK
source identity, descriptor refusal and ordinary exact dependency resolution.
It does not establish process qualification or unexecuted runtime test coverage.

### Proposed profile retention boundary

[PDKCore Profile](../PDKKit/Sources/PDKCore/Profile/DESIGN.md) owns profile values
and canonical selection identity. This host schema stores the serializable
profile definition/claim and exact source bindings only after checked domain
admission. A stored claim does not reconstruct AdmittedPDKProfile. Reopen/replay
uses exact revision/source bindings and re-admission; location profiles and mounts
remain availability. Reuse the existing exact dependency lock and single-database
immutable mutation plan/publication/CAS path. Do not add a profile lock service
or write through dependency databases.

Current input-only descriptor policy is preserved. A producer-output capture may
be inspected, but publishing it requires an explicit domain schema plan with
matching input descriptors and retained producer lineage; no automatic relabeling
or profile alias grants publication. New profile facets/source graph meaning
requires an explicit schema/codec version, canonical ordering and missing/extra/
conflicting-source refusal. Existing PDKDatabaseProcessState cannot be represented
as already containing these proposed facets. Schema/runtime tests own exact
retention and rejection; profile admission owns parsing and source guarantees.

Schema constructors validate canonical claims but do not attest read-time
admission. The host runtime ingestion path requires the checked admitted profile
and exact source bindings before compiling a publication plan; the runtime may
add the admission product dependency without importing it into portable domains.
Replayed canonical data always remains a claim until exact re-admission succeeds.
