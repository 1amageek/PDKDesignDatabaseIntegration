import CircuiteFoundation
import Foundation
import PDKCore

/// A canonical claim, never a persisted admission capability.
public struct PDKDatabaseProfileState: Sendable, Hashable, Codable {
    public static let currentSchemaVersion = 1
    public let schemaVersion: Int
    public let claim: PDKProfileClaim
    public init(claim: PDKProfileClaim) throws(PDKDatabaseProfileError) {
        schemaVersion = Self.currentSchemaVersion; self.claim = claim
        try validate()
    }
    public func validate() throws(PDKDatabaseProfileError) {
        guard schemaVersion == Self.currentSchemaVersion else { throw .unsupportedSchema(schemaVersion) }
        try Self.input(claim.definitionReference); try Self.input(claim.manifestReference)
        for source in claim.definition.sources { try Self.input(source.reference) }
        for source in claim.sourceClosure { try Self.input(source.reference) }
    }
    private static func input(_ reference: ArtifactReference) throws(PDKDatabaseProfileError) {
        guard reference.descriptor.role == .input else { throw .unsupportedDescriptor(reference) }
    }
    private enum CodingKeys: String, CodingKey { case schemaVersion, claim }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let version = try c.decode(Int.self, forKey: .schemaVersion)
        guard version == Self.currentSchemaVersion else { throw PDKDatabaseProfileError.unsupportedSchema(version) }
        try self.init(claim: c.decode(PDKProfileClaim.self, forKey: .claim))
    }
}
