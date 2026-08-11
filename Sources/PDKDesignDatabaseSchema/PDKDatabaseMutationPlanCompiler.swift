import CircuiteFoundation
import CircuiteFoundationCrypto
import DesignDatabaseCore

public struct PDKDatabaseMutationPlanCompiler: Sendable {
    public init() {}

    public func compile(
        _ state: PDKDatabaseProcessState,
        segmentID: DesignMutationPlanSegmentID,
        databaseID: DesignDatabaseID,
        baseRevision: DesignRevisionReference,
        designSchemaBundleDigest: ContentDigest,
        dependencyRootDigest: ContentDigest,
        semanticDependencyGraphDigest: ContentDigest,
        sourceEvidenceDigest: ContentDigest
    ) throws -> DesignMutationPlan {
        let canonicalData = try PDKDatabaseCanonicalCodec.encode(state)
        let payload = Array(canonicalData)
        let digester = SHA256ContentDigester()
        let payloadDigest = try DesignMutationPlanDigest.payload(
            payload,
            using: digester
        )
        let writeCount = try PDKDatabaseCanonicalDocument.pageCount(
            forByteCount: canonicalData.count
        )
        let segment = try DesignMutationPlanSegment(
            id: segmentID,
            schemaID: try PDKDesignDatabaseSchema.schemaID,
            schemaVersion: .v1,
            adapterVersion: PDKDesignDatabaseSchema.adapterVersion,
            targetFacet: try PDKDatabaseFacet.process.designFacetID,
            payload: payload,
            payloadDigest: payloadDigest,
            expectedWriteCount: writeCount
        )
        let budget = try DesignMutationPlanBudget(
            maximumSegmentCount: 1,
            maximumPayloadByteCount: UInt64(canonicalData.count),
            maximumPreparedWriteCount: writeCount,
            maximumValidationReadCount: 1
        )
        let planDigest = try DesignMutationPlanDigest.plan(
            databaseID: databaseID,
            baseRevision: baseRevision,
            designSchemaBundleDigest: designSchemaBundleDigest,
            dependencyRootDigest: dependencyRootDigest,
            semanticDependencyGraphDigest: semanticDependencyGraphDigest,
            sourceEvidenceDigest: sourceEvidenceDigest,
            budget: budget,
            segments: [segment],
            using: digester
        )
        return DesignMutationPlan(
            databaseID: databaseID,
            baseRevision: baseRevision,
            designSchemaBundleDigest: designSchemaBundleDigest,
            dependencyRootDigest: dependencyRootDigest,
            semanticDependencyGraphDigest: semanticDependencyGraphDigest,
            sourceEvidenceDigest: sourceEvidenceDigest,
            budget: budget,
            segments: [segment],
            planDigest: planDigest
        )
    }
}
