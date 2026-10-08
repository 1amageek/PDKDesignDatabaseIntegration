import CircuiteFoundation
import CircuiteFoundationCrypto
import Database
import DesignDatabaseCore
import DesignDatabaseRuntime
import Foundation
import PDKDesignDatabaseSchema

public struct PDKDatabaseProfileRuntimeAdapter: DesignDatabaseRuntimeMutationAdapter, Sendable {
    public let schemaID: DesignSchemaID
    public let schemaVersion = PDKDatabaseProfileSchema.version
    public let adapterVersion = PDKDatabaseProfileSchema.adapterVersion
    public let supportedFacets: Set<DesignFacetID>
    public init() throws {
        schemaID = try PDKDatabaseProfileSchema.schemaID
        supportedFacets = [try PDKDatabaseProfileSchema.facetID]
    }
    public func contribution() throws -> DesignDatabaseRuntimeContribution {
        let digest = try SHA256ContentDigester().digest(data: Data(PDKDatabaseProfileSchema.bindingManifest.utf8))
        return try DesignDatabaseRuntimeContribution(id: DesignDatabaseRuntimeContributionID("lsi.pdk-profile-database"),
            designSchemaMember: DesignSchemaBundleMember(schemaID: schemaID, version: schemaVersion, canonicalDigest: digest),
            bindingDigest: digest, entities: [try PDKDatabaseProfilePage.schemaEntity],
            entityRuntimes: [try DatabaseFrameworkRuntime.entity(PDKDatabaseProfilePage.self)],
            mutationAdapter: self, physicalWriteReclaimers: [self])
    }
    public func validate(_ segment: DesignMutationPlanSegment, in context: DesignDatabaseRuntimeMutationValidation)
        async throws(DesignDatabaseRuntimeMutationAdapterError) -> DesignDatabaseRuntimeValidatedMutation {
        _ = context
        do {
            guard segment.schemaID == schemaID, segment.schemaVersion == schemaVersion,
                  segment.adapterVersion == adapterVersion, segment.targetFacet == (try PDKDatabaseProfileSchema.facetID) else {
                throw PDKDatabaseProfileError.nonCanonicalPayload
            }
            let state = try PDKDatabaseProfileCodec.decode(Data(segment.payload))
            let document = try PDKDatabaseProfileDocument(state: state)
            guard document.rootDigest == segment.payloadDigest,
                  UInt64(document.pages.count) == segment.expectedWriteCount else { throw PDKDatabaseProfileError.nonCanonicalPayload }
            return .init(segmentID: segment.id, materializationPayload: segment.payload)
        } catch { throw .invalidPayload(reason: "Invalid canonical PDK profile payload") }
    }
    public func materializeValidatedMutation(_ validation: DesignDatabaseRuntimeValidatedMutationRecord,
        for segment: DesignMutationPlanSegment, in context: DesignDatabaseRuntimeMutationRestoration)
        throws(DesignDatabaseRuntimeMutationAdapterError) -> any DesignDatabaseRuntimePreparedMutation {
        _ = context
        do {
            guard validation.materializationPayloadDigest == validation.segmentPayloadDigest else {
                throw PDKDatabaseProfileError.nonCanonicalPayload
            }
            let document = try PDKDatabaseProfileDocument(validatedData: Data(validation.materializationPayload))
            guard document.rootDigest == segment.payloadDigest,
                  UInt64(document.pages.count) == segment.expectedWriteCount else { throw PDKDatabaseProfileError.nonCanonicalPayload }
            return PDKDatabaseProfilePreparedMutation(segmentID: validation.segmentID,
                pages: document.pages, facetRootDigest: document.rootDigest, changeContributionDigest: document.rootDigest)
        } catch { throw .invalidPayload(reason: "Invalid validated PDK profile capsule") }
    }
}
