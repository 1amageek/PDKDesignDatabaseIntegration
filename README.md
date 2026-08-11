# PDKDesignDatabaseIntegration

Host-only DesignDatabase integration for canonical process, layer, device, corner,
cross-view mapping, and PDK asset content identities.

```mermaid
flowchart LR
  Manifest["PDKManifest + validated assets"] --> Projection["Locator-free process state"]
  Projection --> Schema["PDKDesignDatabaseSchema"]
  Schema --> Pages["Content-addressed facet pages"]
  Pages --> Runtime["PDKDesignDatabaseRuntimeAdapter"]
  Runtime --> DDB["DesignDatabaseRuntime"]
  DDB --> Framework["fixed database-framework public API"]
  DDB --> Snapshot["Exact process snapshot"]
```

`PDKDatabaseProcessState` stores exact `ArtifactReference` values but never stores an
asset path, locator, mount, provider, or availability. The original manifest artifact is
retained as content evidence. Asset locations are used only before import; the synthetic
paths created by `validationManifest()` are bounded adapter inputs for the pure
`PDKManifestValidator` and are not encoded into canonical state.

The process facet is `pdk.process`. Pages are partitioned by facet and canonical document
digest, so an inherited immutable root resolves without revision-relative copying. The
runtime contribution uses only the public fixed-framework API and publishes pages,
candidate manifest, and receipt in the DesignDatabase transaction owned by Runtime.

## Build

```bash
swift build --target PDKDesignDatabaseSchema --jobs 1
swift build --target PDKDesignDatabaseRuntimeAdapter --jobs 1
swift build --target PDKDesignDatabaseIntegrationTests --jobs 1
```

Schema, runtime, and test targets compile. The combined behavioral corpus in
`StandardCellLibraryDesignDatabaseIntegration` exercises PDK candidate publication and
exact snapshot projection. Migration, portability lanes, and retained full acceptance
evidence remain open.
