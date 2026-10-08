import CircuiteFoundation
import CircuiteFoundationCrypto
import DesignDatabaseCore

public struct PDKDatabaseProfilePlanCompiler: Sendable {
    public init() {}
    public func compile(_ state: PDKDatabaseProfileState, segmentID: DesignMutationPlanSegmentID,
        databaseID: DesignDatabaseID, baseRevision: DesignRevisionReference,
        designSchemaBundleDigest: ContentDigest, dependencyRootDigest: ContentDigest,
        semanticDependencyGraphDigest: ContentDigest, sourceEvidenceDigest: ContentDigest) throws -> DesignMutationPlan {
        let document = try PDKDatabaseProfileDocument(state: state)
        let payload = Array(document.canonicalData), writes = UInt64(document.pages.count)
        let segment = try DesignMutationPlanSegment(id: segmentID, schemaID: PDKDatabaseProfileSchema.schemaID,
            schemaVersion: PDKDatabaseProfileSchema.version, adapterVersion: PDKDatabaseProfileSchema.adapterVersion,
            targetFacet: PDKDatabaseProfileSchema.facetID, payload: payload,
            payloadDigest: document.rootDigest, expectedWriteCount: writes)
        let budget = try DesignMutationPlanBudget(maximumSegmentCount: 1,
            maximumPayloadByteCount: UInt64(payload.count), maximumPreparedWriteCount: writes, maximumValidationReadCount: 1)
        let digest = try DesignMutationPlanDigest.plan(databaseID: databaseID, baseRevision: baseRevision,
            designSchemaBundleDigest: designSchemaBundleDigest, dependencyRootDigest: dependencyRootDigest,
            semanticDependencyGraphDigest: semanticDependencyGraphDigest, sourceEvidenceDigest: sourceEvidenceDigest,
            budget: budget, segments: [segment], using: SHA256ContentDigester())
        return DesignMutationPlan(databaseID: databaseID, baseRevision: baseRevision,
            designSchemaBundleDigest: designSchemaBundleDigest, dependencyRootDigest: dependencyRootDigest,
            semanticDependencyGraphDigest: semanticDependencyGraphDigest, sourceEvidenceDigest: sourceEvidenceDigest,
            budget: budget, segments: [segment], planDigest: digest)
    }
}
