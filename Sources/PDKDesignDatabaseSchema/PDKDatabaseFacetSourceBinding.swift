import CircuiteFoundation

public struct PDKDatabaseFacetSourceBinding: Sendable, Hashable, Codable {
    public static let currentSchemaVersion = 1

    public let schemaVersion: Int
    public let sourceRevision: DesignRevisionReference
    public let sourceFacet: PDKDatabaseFacet
    public let sourceRootDigest: ContentDigest

    public init(
        sourceRevision: DesignRevisionReference,
        sourceFacet: PDKDatabaseFacet = .process,
        sourceRootDigest: ContentDigest
    ) throws(PDKDatabaseSchemaError) {
        guard sourceFacet == .process else {
            throw .invalidSourceBinding(
                reason: "PDK consumers must bind the canonical process facet."
            )
        }
        schemaVersion = Self.currentSchemaVersion
        self.sourceRevision = sourceRevision
        self.sourceFacet = sourceFacet
        self.sourceRootDigest = sourceRootDigest
    }

    public func validate() throws(PDKDatabaseSchemaError) {
        guard schemaVersion == Self.currentSchemaVersion else {
            throw .invalidSourceBinding(
                reason: "Unsupported PDK source-binding schema version \(schemaVersion)."
            )
        }
        guard sourceFacet == .process else {
            throw .invalidSourceBinding(
                reason: "PDK consumers must bind the canonical process facet."
            )
        }
    }
}
