# Profile Retention Schema

## Purpose and Scope
Parent: [Schema](../DESIGN.md). No children. Own independent schema `lsi.pdk-profile` v1,
facet `pdk.profile`, adapter `1.0.0`, canonical profile document v1 and immutable plan compiler.
## Responsibilities and Boundaries
Store the existing full checked PDKProfileClaim; definition, selected closure and ordered edges remain Core-owned.
No availability URLs, roots or operational budgets enter canonical state. Decoded state is untrusted claim data.
## Related Designs
| Design | Relationship | Contract Used | Summary | Cautions |
|---|---|---|---|---|
| [Schema](../DESIGN.md) | parent | Native schema boundary | Composes independent persistence responsibilities | Preserve process-v1 contracts |
| [Core profile](../../../../../Foundation/PDKKit/Sources/PDKCore/Profile/DESIGN.md) | depends on | Claim/value codecs | Supplies the retained domain claim | Do not duplicate semantic schema |
| [Runtime](../../PDKDesignDatabaseRuntimeAdapter/ProfileRetention/DESIGN.md) | used by | Canonical pages and plans | Publishes and reads profile documents | Admission is runtime ingestion responsibility |
| [Profile tests](../../../Tests/PDKDatabaseProfileTests/DESIGN.md) | used by | Canonical payload and descriptor refusals | Owns behavioral schema proof | Native host evidence only |
## Architecture
```text
claim -> state-v1 -> sorted native JSON -> digest -> profile pages -> immutable segment
```
## Contracts and Invariants
State has exactly schemaVersion and claim. Input-only policy checks definition/manifest and every declared/source-closure reference.
Output-role identity is refused without relabeling. Claim ordering remains Core ordering, including lexical dependency order.
`PDKDatabaseProfilePage` owns a unique entity and profile directory; fields mirror the native immutable page contract.
Process-v1 entity, all-assets policy and registration are unchanged. No indexes, relationships, security or ontology declarations are added.
Persistent identities are entity `PDKDatabaseProfilePage`, String `id`, fields in
declared order `id,ordinal,pageCount,documentByteCount,documentDigest,payload`, and
directory `design-database/pdk-profile/{documentDigest}/pages`. Storage identity is
`PDKDesignDatabaseSchema.PDKDatabaseProfilePage.v1`. This is an additive entity;
no existing fields are renamed, renumbered or migrated.
Native codec checks a host-representable document bound before decode and before publication after encode.
These native Foundation codecs do not claim cooperative JSON allocation admission. No CapturedPDKSource is fabricated.
## State, Ownership, and Lifecycle
Data/ByteString retain canonical backing; pages own slices. State retains the Core claim owner.
## Failure, Concurrency, and Constraints
Typed failures cover unsupported schema/descriptor, malformed/noncanonical payload, page/document bound and digest mismatch.
Immutable values are Sendable; there is no mutable schema state.
The Persistable page's mutable fields are value-local copies, never shared mutable
stored properties. Native is the supported host product; no target-dependent state exists.
## Verification and Change Impact
[Profile tests](../../../Tests/PDKDatabaseProfileTests/DESIGN.md) verify canonical roundtrip, unknown/duplicate/schema refusal,
ordered graph identity, input-only descriptor policy and unchanged process behavior.
Schema/entity membership changes require new contribution identity/version and registration proof.
