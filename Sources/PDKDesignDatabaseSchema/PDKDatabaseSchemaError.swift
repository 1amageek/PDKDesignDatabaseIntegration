import PDKCore

public enum PDKDatabaseSchemaError: Error, Sendable, Hashable {
    case invalidManifest([PDKValidationFinding])
    case missingAssetArtifacts([String])
    case unexpectedAssetArtifacts([String])
    case invalidManifestArtifactDescriptor
    case assetDescriptorMismatch(assetID: String)
    case assetDigestMismatch(assetID: String)
    case assetByteCountMismatch(assetID: String)
    case assetByteCountOverflow(assetID: String)
    case invalidSourceBinding(reason: String)
    case unsupportedSchemaVersion(Int)
    case nonCanonicalOrdering
    case encodingFailed(reason: String)
    case decodingFailed(reason: String)
    case nonCanonicalPayload
    case invalidPageByteCount(Int)
    case pageCountOverflow
}
