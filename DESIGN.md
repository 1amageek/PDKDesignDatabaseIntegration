# PDKDesignDatabaseIntegration

## Purpose and Scope

Host-only domain schema and runtime integration. Parent: [LSI](../../DESIGN.md).
This package owns canonical process/profile facets and admitted profile runtime
ingestion, retained claim reading and exact re-admission. SwiftPM target boundaries are listed in [Package.swift](Package.swift).
Children: [Schema](Sources/PDKDesignDatabaseSchema/DESIGN.md) and
[Runtime](Sources/PDKDesignDatabaseRuntimeAdapter/DESIGN.md).

## Responsibilities and Boundaries

Schema targets own canonical domain state and exact source bindings. Runtime
adapters compose validated state with DesignDatabase's public runtime contracts.
Domain engines own algorithms; DesignDatabase owns storage and publication.

## Related Designs

| Design | Relationship | Contract Used | Summary | Cautions |
|---|---|---|---|---|
| [LSI](../../DESIGN.md) | parent | Integration boundary | Defines host domain integration | Host-only dependencies stay outside portable domains |
| [Schema](Sources/PDKDesignDatabaseSchema/DESIGN.md) | child | Canonical state and plans | Owns process and profile persistence meaning | Serialized claims do not grant admission |
| [Runtime](Sources/PDKDesignDatabaseRuntimeAdapter/DESIGN.md) | child | Contributions, ingestion and reading | Composes schemas with database runtime | Host explicitly registers contributions |
| [PDKKit](../../Foundation/PDKKit/DESIGN.md) | depends on | Existing public products pinned by Package.swift | Supplies checked PDK values and admission | Agree with the composing host revision |
| [DesignDatabase](../../Foundation/DesignDatabase/DESIGN.md) | depends on | Exact revision, facets and runtime contribution | Owns immutable publication and storage | Fixed public database API |
| [Xcircuite](../../Platform/Xcircuite/DESIGN.md) | used by | Schema and runtime adapter products | Composes domain integration in the project host | Resolve exact revisions without overrides |

## Architecture

```text
Domain values + exact source facets -> schema/codec/plan
    -> runtime adapter -> DesignDatabase public runtime -> Xcircuite composition
```

## Contracts and Invariants

[Package.swift](Package.swift) retains immutable revisions shared with the composing
host. PDK identity belongs to [PDKCore](../../Foundation/PDKKit/Sources/PDKCore/Identity/DESIGN.md);
this package retains exact source references without inferring identity from
availability. Existing canonical codecs and source admission own domain state.
PDK input-only database admission does not become producer-output admission.

## Verification and Change Impact

The package manifest consumes the [CoreSpice host deployment contract](../../Products/CoreSpice/DESIGN.md#responsibilities-and-boundaries) through its exact dependency closure. Changes to that contract require resolution and affected host-product verification.

Existing schema/runtime tests verify process-v1 behavior. The
[Schema](Sources/PDKDesignDatabaseSchema/DESIGN.md) and
[Runtime](Sources/PDKDesignDatabaseRuntimeAdapter/DESIGN.md) own the implemented
profile contracts and link their dedicated behavioral test owner. Three profile
methods verify canonical claim/graph retention, input-only descriptor and exact
binding refusals, and actual SQLite close/reopen followed by fresh re-admission.
The process/schema methods retain canonical-state and publication/refusal evidence;
the [Runtime owner](Sources/PDKDesignDatabaseRuntimeAdapter/DESIGN.md) defines the
bounded exact-reader and public SQLite retention/reopen proof.
These proofs cover the native host paths exercised; they do not establish
numerical correctness or process qualification. Changes to either module require
checking its direct consumers and the composing host's explicit registration.

## Final Dependency Floor Compatibility

[Package.swift](Package.swift) owns the final exact CircuiteFoundation, PDKKit and
DesignDatabase selectors. The canonical PDK/domain and database source contracts
remain unchanged. Existing process and admitted-profile Runtime tests exercise
actual public SQLite publication, source-binding refusal, bounded live reads,
retained exact reopening and authorization through the final lower public source
resource boundary. Existing schema/reader evidence remains valid; this adoption
changes no model, codec, profile authority or domain law and does not qualify a
manufacturing process or calibration data.
