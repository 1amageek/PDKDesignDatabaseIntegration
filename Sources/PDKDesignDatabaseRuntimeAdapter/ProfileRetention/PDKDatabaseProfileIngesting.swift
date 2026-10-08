import CircuiteFoundation
import DesignDatabaseCore
import PDKCore
import PDKProfileAdmission

public protocol PDKDatabaseProfileIngesting: Sendable {
    func compile(admitted: AdmittedPDKProfile, sourceBindings: [PDKProfileSource],
        segmentID: DesignMutationPlanSegmentID, databaseID: DesignDatabaseID, baseRevision: DesignRevisionReference,
        designSchemaBundleDigest: ContentDigest, dependencyRootDigest: ContentDigest,
        semanticDependencyGraphDigest: ContentDigest, sourceEvidenceDigest: ContentDigest,
        resources: any PDKAdmissionResourceAccounting) throws -> DesignMutationPlan
}
