import CircuiteFoundation
import CircuiteFoundationCrypto
import Database
import DesignDatabaseCore
import DesignDatabaseRuntime
import PDKDesignDatabaseRuntimeAdapter
import PDKDesignDatabaseSchema
import Testing

@Suite("PDK DesignDatabase runtime")
struct PDKDatabaseRuntimeTests {
    @Test("candidate process state round-trips while an invalid overlay publishes nothing")
    func candidateRoundTripAndInvalidOverlayRejection() async throws {
        let registration = try DesignDatabaseRuntimeRegistrationBuilder().build(
            schemaVersion: Schema.Version(1, 0, 0),
            contributions: [try PDKDesignDatabaseRuntimeAdapter().contribution()]
        )
        let locator = try DesignDatabaseLocator(
            namespace: "tests",
            segments: ["pdk-integration"]
        )
        let databaseID = try DesignDatabaseID(high: 31, low: 32)
        let genesisRevisionID = DesignRevisionID(high: 0, low: 1)
        let subjectScopeID = try DesignAuthorizationSubjectScopeID(high: 33, low: 34)
        let createOperationID = try DesignDatabaseOperationID(rawValue: "create-pdk")
        let capabilities = try DesignCapabilitySet([])
        let canonicalCreate = try DesignDatabaseRuntimeGenesisRequest(
            locator: locator,
            databaseID: databaseID,
            genesisRevisionID: genesisRevisionID,
            authorizationSubjectScopeID: subjectScopeID,
            operationID: createOperationID,
            declaredFeatureCapabilities: capabilities,
            initialSchemaBundle: registration.designSchemaBundle,
            registrationDigest: registration.registrationDigest
        )
        let provider = DesignDatabaseRuntimeProvider(
            registration: registration,
            containerProvider: PDKDatabaseTestContainerProvider(),
            authorizationSubjectScopeID: subjectScopeID,
            creationRequestedAuthorization: DesignDatabaseAuthorizationGrantSet([
                .read,
                .proposeCandidate,
                .inspectOwnOperationOutcome,
            ]),
            authorizer: PDKDatabaseTestAuthorizer()
        )
        let handle = try await provider.create(DesignDatabaseCreateRequest(
            locator: locator,
            databaseID: databaseID,
            genesisRevisionID: genesisRevisionID,
            operationID: createOperationID,
            initialSchemaBundle: registration.designSchemaBundle,
            declaredFeatureCapabilities: capabilities,
            requestDigest: canonicalCreate.requestDigest
        ))
        let genesis = handle.genesisRevision
        let fixture = try makePDKFixture()
        let state = try PDKDatabaseProcessState(
            manifest: fixture.manifest,
            manifestArtifact: fixture.manifestArtifact,
            assetArtifacts: fixture.assetArtifacts
        )
        let plan = try await makePlan(
            state,
            segmentID: "pdk-process",
            base: genesis,
            handle: handle
        )
        let receipt = try await submit(
            plan,
            operationID: "import-pdk-process",
            handle: handle
        )
        let candidate = try await handle.openSnapshot(at: receipt.candidateRevision)
        let restored = try await PDKDesignDatabaseSnapshotReader().readProcess(
            from: candidate,
            budget: PDKDatabaseReadBudget()
        )
        #expect(restored == state)
        #expect(try await handle.resolve(.named(.main)) == genesis)
        #expect(await candidate.close() == .closed)

        let invalidPlan = try forgeInvalidPayload(
            from: plan,
            payload: Array("{}".utf8)
        )
        let invalidOperationID = try DesignDatabaseOperationID(
            rawValue: "reject-invalid-pdk-overlay"
        )
        let invalidSubmission = DesignCommitSubmission(
            operationID: invalidOperationID,
            plan: invalidPlan,
            requestDigest: try DesignMutationPlanDigest.request(
                operationID: invalidOperationID,
                planDigest: invalidPlan.planDigest,
                using: SHA256ContentDigester()
            )
        )
        switch try await handle.submit(invalidSubmission) {
        case .rejected(let rejection):
            #expect(
                try await handle.commitStatus(
                    operation: rejection.operation,
                    requestDigest: invalidSubmission.requestDigest
                ) == .rejected(rejection)
            )
        case .committed:
            Issue.record("An invalid PDK overlay was committed.")
        case .outcomeUnknown:
            Issue.record("The in-memory invalid PDK outcome was unknown.")
        }
        #expect(try await handle.resolve(.named(.main)) == genesis)
        #expect(await handle.close() == .closed)
        #expect(await provider.close() == .closed)
    }

    private func makePlan(
        _ state: PDKDatabaseProcessState,
        segmentID: String,
        base: DesignRevisionReference,
        handle: any DesignDatabaseHandle
    ) async throws -> DesignMutationPlan {
        let snapshot = try await handle.openSnapshot(at: base)
        do {
            let plan = try PDKDatabaseMutationPlanCompiler().compile(
                state,
                segmentID: DesignMutationPlanSegmentID(rawValue: segmentID),
                databaseID: handle.databaseID,
                baseRevision: base,
                designSchemaBundleDigest: snapshot.designSchemaBundleDigest,
                dependencyRootDigest: snapshot.dependencyRootDigest,
                semanticDependencyGraphDigest: snapshot.semanticDependencyGraphDigest,
                sourceEvidenceDigest: state.manifestArtifact.digest
            )
            #expect(await snapshot.close() == .closed)
            return plan
        } catch {
            _ = await snapshot.close()
            throw error
        }
    }

    private func submit(
        _ plan: DesignMutationPlan,
        operationID: String,
        handle: any DesignDatabaseHandle
    ) async throws -> DesignCommitReceipt {
        let operation = try DesignDatabaseOperationID(rawValue: operationID)
        let submission = DesignCommitSubmission(
            operationID: operation,
            plan: plan,
            requestDigest: try DesignMutationPlanDigest.request(
                operationID: operation,
                planDigest: plan.planDigest,
                using: SHA256ContentDigester()
            )
        )
        switch try await handle.submit(submission) {
        case .committed(let receipt):
            return receipt
        case .rejected(let rejection):
            throw PDKDatabaseRuntimeTestFailure("Candidate rejected: \(rejection)")
        case .outcomeUnknown:
            throw PDKDatabaseRuntimeTestFailure(
                "The in-memory candidate outcome was unknown."
            )
        }
    }

    private func forgeInvalidPayload(
        from plan: DesignMutationPlan,
        payload: [UInt8]
    ) throws -> DesignMutationPlan {
        let source = try #require(plan.segments.first)
        let payloadDigest = try DesignMutationPlanDigest.payload(
            payload,
            using: SHA256ContentDigester()
        )
        let segment = try DesignMutationPlanSegment(
            id: source.id,
            schemaID: source.schemaID,
            schemaVersion: source.schemaVersion,
            adapterVersion: source.adapterVersion,
            targetFacet: source.targetFacet,
            identityPlan: source.identityPlan,
            payload: payload,
            payloadDigest: payloadDigest,
            expectedWriteCount: source.expectedWriteCount
        )
        let planDigest = try DesignMutationPlanDigest.plan(
            databaseID: plan.databaseID,
            baseRevision: plan.baseRevision,
            designSchemaBundleDigest: plan.designSchemaBundleDigest,
            dependencyRootDigest: plan.dependencyRootDigest,
            semanticDependencyGraphDigest: plan.semanticDependencyGraphDigest,
            sourceEvidenceDigest: plan.sourceEvidenceDigest,
            budget: plan.budget,
            segments: [segment],
            using: SHA256ContentDigester()
        )
        return DesignMutationPlan(
            databaseID: plan.databaseID,
            baseRevision: plan.baseRevision,
            designSchemaBundleDigest: plan.designSchemaBundleDigest,
            dependencyRootDigest: plan.dependencyRootDigest,
            semanticDependencyGraphDigest: plan.semanticDependencyGraphDigest,
            sourceEvidenceDigest: plan.sourceEvidenceDigest,
            budget: plan.budget,
            segments: [segment],
            planDigest: planDigest
        )
    }
}

private struct PDKDatabaseRuntimeTestFailure: Error {
    let message: String

    init(_ message: String) {
        self.message = message
    }
}
