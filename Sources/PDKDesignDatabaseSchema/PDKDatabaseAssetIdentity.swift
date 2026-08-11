import CircuiteFoundation
import PDKCore

public struct PDKDatabaseAssetIdentity: Sendable, Hashable, Codable {
    public let assetID: String
    public let role: PDKAssetRole
    public let kind: ArtifactKind
    public let format: ArtifactFormat
    public let required: Bool
    public let content: ArtifactReference
    public let cornerIDs: [String]
    public let metadata: [String: String]

    public init(
        assetID: String,
        role: PDKAssetRole,
        kind: ArtifactKind,
        format: ArtifactFormat,
        required: Bool,
        content: ArtifactReference,
        cornerIDs: [String],
        metadata: [String: String]
    ) {
        self.assetID = assetID
        self.role = role
        self.kind = kind
        self.format = format
        self.required = required
        self.content = content
        self.cornerIDs = Array(Set(cornerIDs)).sorted()
        self.metadata = metadata
    }
}
