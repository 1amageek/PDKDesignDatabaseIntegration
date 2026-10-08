import CircuiteFoundation
import DesignDatabaseCore
import PDKCore
import PDKDesignDatabaseSchema
import PDKProfileAdmission

public struct NativePDKDatabaseProfileIngester: PDKDatabaseProfileIngesting {
    public init() {}
    public func compile(admitted: AdmittedPDKProfile, sourceBindings: [PDKProfileSource],
        segmentID: DesignMutationPlanSegmentID, databaseID: DesignDatabaseID, baseRevision: DesignRevisionReference,
        designSchemaBundleDigest: ContentDigest, dependencyRootDigest: ContentDigest,
        semanticDependencyGraphDigest: ContentDigest, sourceEvidenceDigest: ContentDigest,
        resources: any PDKAdmissionResourceAccounting) throws -> DesignMutationPlan {
        try resources.check()
        let state = try PDKDatabaseProfileState(claim: admitted.claim)
        guard admitted.definitionSource.reference == admitted.claim.definitionReference,
              admitted.manifest.reference == admitted.claim.manifestReference else {
            throw PDKDatabaseProfileRuntimeError.exactInputMismatch
        }
        let expected = admitted.claim.sourceClosure
        for index in sourceBindings.indices {
            let binding = sourceBindings[index]
            for prior in sourceBindings[..<index] {
                try step(prior, binding, resources)
                guard prior.sourceKey != binding.sourceKey else { throw PDKDatabaseProfileRuntimeError.duplicateBinding(binding.sourceKey) }
            }
            var found = false
            for source in expected {
                try step(source, binding, resources)
                if source.sourceKey == binding.sourceKey {
                    guard source == binding else { throw PDKDatabaseProfileRuntimeError.conflictingBinding(binding.sourceKey) }
                    found = true
                }
            }
            guard found else { throw PDKDatabaseProfileRuntimeError.unexpectedBinding(binding.sourceKey) }
        }
        for source in expected {
            var bindingFound = false, observed = false
            for binding in sourceBindings {
                try step(source, binding, resources)
                if source.sourceKey == binding.sourceKey { bindingFound = true }
            }
            guard bindingFound else { throw PDKDatabaseProfileRuntimeError.missingBinding(source.sourceKey) }
            for input in admitted.sourceInputs {
                try resources.check()
                _ = try resources.reserve(.init(dimension: .parserWork, amount: UInt64(input.sourceKey.utf8.count) + UInt64(source.sourceKey.utf8.count) + 1))
                if input.sourceKey == source.sourceKey, input.reference == source.reference { observed = true }
            }
            guard observed else { throw PDKDatabaseProfileRuntimeError.conflictingBinding(source.sourceKey) }
        }
        try resources.check()
        let plan = try PDKDatabaseProfilePlanCompiler().compile(state, segmentID: segmentID,
            databaseID: databaseID, baseRevision: baseRevision, designSchemaBundleDigest: designSchemaBundleDigest,
            dependencyRootDigest: dependencyRootDigest, semanticDependencyGraphDigest: semanticDependencyGraphDigest,
            sourceEvidenceDigest: sourceEvidenceDigest)
        try resources.check()
        return plan
    }
    private func step(_ left: PDKProfileSource, _ right: PDKProfileSource,
                      _ resources: any PDKAdmissionResourceAccounting) throws {
        try resources.check()
        try charge(left, resources); try charge(right, resources)
    }
    private func charge(_ source: PDKProfileSource, _ resources: any PDKAdmissionResourceAccounting) throws {
        _ = try resources.reserve(.init(dimension: .parserWork, amount: 1))
        for value in [source.sourceKey, source.assetID ?? "", source.reference.digest.hexadecimalValue,
                      source.reference.descriptor.kind.rawValue, source.reference.descriptor.format.rawValue] {
            let byteCount = UInt64(value.utf8.count)
            if byteCount > 0 {
                _ = try resources.reserve(.init(dimension: .parserWork, amount: byteCount))
            }
        }
        for route in source.logicalRoutes {
            _ = try resources.reserve(.init(dimension: .parserWork, amount: UInt64(route.utf8.count)))
            _ = try resources.reserve(.init(dimension: .parserWork, amount: 1))
        }
    }
}
