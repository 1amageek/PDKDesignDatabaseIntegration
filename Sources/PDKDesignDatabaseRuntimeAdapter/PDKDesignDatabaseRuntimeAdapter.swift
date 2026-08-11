import CircuiteFoundation
import CircuiteFoundationCrypto
import Database
import DesignDatabaseCore
import DesignDatabaseRuntime
import Foundation
import PDKCore
import PDKDesignDatabaseSchema

public struct PDKDesignDatabaseRuntimeAdapter:
    DesignDatabaseRuntimeMutationAdapter,
    Sendable
{
    public let schemaID: DesignSchemaID
    public let schemaVersion = SchemaVersion.v1
    public let adapterVersion = PDKDesignDatabaseSchema.adapterVersion
    public let supportedFacets: Set<DesignFacetID>

    public init() throws {
        schemaID = try PDKDesignDatabaseSchema.schemaID
        supportedFacets = [try PDKDatabaseFacet.process.designFacetID]
    }

    public func contribution() throws -> DesignDatabaseRuntimeContribution {
        let bindingDigest = try SHA256ContentDigester().digest(
            data: Data(PDKDesignDatabaseSchema.bindingManifest.utf8)
        )
        return try DesignDatabaseRuntimeContribution(
            id: DesignDatabaseRuntimeContributionID("lsi.pdk-design-database"),
            designSchemaMember: DesignSchemaBundleMember(
                schemaID: schemaID,
                version: schemaVersion,
                canonicalDigest: bindingDigest
            ),
            bindingDigest: bindingDigest,
            entities: [try PDKDatabaseFacetPage.schemaEntity],
            entityRuntimes: [
                try DatabaseFrameworkRuntime.entity(PDKDatabaseFacetPage.self),
            ],
            mutationAdapter: self,
            physicalWriteReclaimers: [self]
        )
    }

    public func validate(
        _ segment: DesignMutationPlanSegment,
        in context: DesignDatabaseRuntimeMutationValidation
    ) async throws(DesignDatabaseRuntimeMutationAdapterError)
        -> DesignDatabaseRuntimeValidatedMutation {
        _ = context
        let processFacetID: DesignFacetID
        do {
            processFacetID = try PDKDatabaseFacet.process.designFacetID
        } catch {
            throw .invalidPayload(reason: String(describing: error))
        }
        guard segment.schemaID == schemaID,
              segment.schemaVersion == schemaVersion,
              segment.adapterVersion == adapterVersion,
              segment.targetFacet == processFacetID else {
            throw .invalidPayload(reason: "The PDK segment binding is not registered.")
        }
        let state: PDKDatabaseProcessState
        do {
            state = try PDKDatabaseCanonicalCodec.decode(Data(segment.payload))
        } catch PDKDatabaseSchemaError.invalidManifest(let findings) {
            throw .validationFailed(
                diagnostics: findings.map(Self.diagnostic),
                diagnosticsDigest: segment.payloadDigest
            )
        } catch let error {
            throw .invalidPayload(reason: String(describing: error))
        }
        let document: PDKDatabaseCanonicalDocument
        do {
            document = try PDKDatabaseCanonicalDocument(state: state)
        } catch PDKDatabaseSchemaError.invalidManifest(let findings) {
            throw .validationFailed(
                diagnostics: findings.map(Self.diagnostic),
                diagnosticsDigest: segment.payloadDigest
            )
        } catch let error {
            throw .invalidPayload(reason: String(describing: error))
        }
        guard document.pages.count == segment.expectedWriteCount else {
            throw .invalidPayload(
                reason: "The declared write count does not match the canonical page count."
            )
        }
        let observedPayloadDigest: ContentDigest
        do {
            observedPayloadDigest = try DesignMutationPlanDigest.payload(
                segment.payload,
                using: SHA256ContentDigester()
            )
        } catch {
            throw .invalidPayload(reason: String(describing: error))
        }
        guard observedPayloadDigest == segment.payloadDigest,
              document.facetRootDigest == segment.payloadDigest else {
            throw .invalidPayload(
                reason: "The canonical PDK payload digest does not match the segment."
            )
        }
        return DesignDatabaseRuntimeValidatedMutation(
            segmentID: segment.id,
            materializationPayload: segment.payload
        )
    }

    public func materializeValidatedMutation(
        _ validation: DesignDatabaseRuntimeValidatedMutationRecord,
        for segment: DesignMutationPlanSegment,
        in context: DesignDatabaseRuntimeMutationRestoration
    ) throws(DesignDatabaseRuntimeMutationAdapterError)
        -> any DesignDatabaseRuntimePreparedMutation {
        _ = context
        do {
            guard validation.materializationPayloadDigest
                    == validation.segmentPayloadDigest else {
                throw DesignDatabaseRuntimeMutationAdapterError.invalidPayload(
                    reason: "The validated PDK capsule is not the canonical segment payload."
                )
            }
            let materialization = try PDKDatabaseCanonicalDocument
                .materializeValidated(
                    canonicalData: Data(validation.materializationPayload)
                )
            guard UInt64(materialization.pages.count) == segment.expectedWriteCount,
                  materialization.facetRootDigest == segment.payloadDigest else {
                throw DesignDatabaseRuntimeMutationAdapterError.invalidPayload(
                    reason: "The materialized PDK pages do not match the validated segment."
                )
            }
            return PDKDatabasePreparedMutation(
                segmentID: validation.segmentID,
                pages: materialization.pages,
                facetRootDigest: materialization.facetRootDigest,
                changeContributionDigest: materialization.facetRootDigest
            )
        } catch let error as DesignDatabaseRuntimeMutationAdapterError {
            throw error
        } catch {
            throw .invalidPayload(
                reason: "The validated PDK input could not be materialized: \(error)"
            )
        }
    }

    private static func diagnostic(_ finding: PDKValidationFinding) -> DesignDiagnostic {
        DesignDiagnostic(
            code: .trusted(finding.code),
            severity: finding.severity == .info
                ? .information
                : finding.severity == .warning ? .warning : .error,
            summary: finding.message,
            detail: finding.entity,
            suggestedActions: finding.suggestedActions.map {
                SuggestedAction(code: $0, summary: $0)
            }
        )
    }
}
