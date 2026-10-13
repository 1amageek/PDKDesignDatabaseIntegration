import CircuiteFoundation
import CircuiteFoundationCrypto
import Database
import DesignDatabaseCore
import DesignDatabaseRuntime
import Foundation
import PDKDesignDatabaseRuntimeAdapter
import PDKDesignDatabaseSchema
import Testing

@Suite("PDK DesignDatabase runtime")
struct PDKDatabaseRuntimeTests {
    @Test("candidate process state round-trips while an invalid overlay publishes nothing", .timeLimit(.minutes(1)))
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
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("pdk-runtime-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer {
            do { try FileManager.default.removeItem(at: directory) }
            catch { Issue.record("The SQLite fixture could not remove its directory: \(error)") }
        }
        let containerProvider = PDKSQLiteTestContainerProvider(
            path: directory.appendingPathComponent("database.sqlite").path
        )
        let authorizer = PDKReadTestAuthorizer()
        let provider = DesignDatabaseRuntimeProvider(
            registration: registration,
            containerProvider: containerProvider,
            authorizationSubjectScopeID: subjectScopeID,
            creationRequestedAuthorization: DesignDatabaseAuthorizationGrantSet([
                .read,
                .proposeCandidate,
                .inspectOwnOperationOutcome,
                .retain,
            ]),
            authorizer: authorizer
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
        defer {
            _ = await handle.close()
            _ = await provider.close()
        }
        let genesis = handle.genesisRevision
        let closedGenesis = try await handle.openSnapshot(at: genesis)
        #expect(await closedGenesis.close() == .closed)
        do {
            _ = try await PDKDesignDatabaseSnapshotReader().readProcess(
                from: closedGenesis, budget: PDKDatabaseReadBudget()
            )
            Issue.record("A closed absent process facet returned a successful read.")
        } catch DesignDatabaseRuntimeReadError.snapshotClosed {}
        do {
            _ = try await NativePDKDatabaseProfileReader().readProfile(
                from: closedGenesis, budget: PDKDatabaseReadBudget()
            )
            Issue.record("A closed absent profile facet returned a successful read.")
        } catch DesignDatabaseRuntimeReadError.snapshotClosed {}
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
        defer { _ = await candidate.close() }
        let restored = try await PDKDesignDatabaseSnapshotReader().readProcess(
            from: candidate,
            budget: PDKDatabaseReadBudget()
        )
        #expect(restored == state)
        let document = try PDKDatabaseCanonicalDocument(state: state)
        let exactBudget = try PDKDatabaseReadBudget(maximumDocumentByteCount: document.canonicalData.count)
        #expect(try await PDKDesignDatabaseSnapshotReader().readProcess(from: candidate, budget: exactBudget) == state)
        do {
            _ = try await PDKDesignDatabaseSnapshotReader().readProcess(
                from: candidate,
                budget: PDKDatabaseReadBudget(maximumDocumentByteCount: document.canonicalData.count - 1)
            )
            Issue.record("A process document exceeded its caller byte budget.")
        } catch PDKDatabaseReadError.documentByteBudgetExceeded {}
        let originalPage = try #require(document.pages.first)
        #expect(document.pages.count == 1)
        var corruptPage = originalPage
        corruptPage.documentByteCount = UInt64.max
        try await containerProvider.rewriteProcessPage(corruptPage)
        do {
            _ = try await PDKDesignDatabaseSnapshotReader().readProcess(from: candidate, budget: exactBudget)
            Issue.record("Unbounded persisted metadata reached document assembly.")
        } catch PDKDatabaseReadError.documentByteBudgetExceeded {}
        corruptPage.documentByteCount = 1
        try await containerProvider.rewriteProcessPage(corruptPage)
        do {
            _ = try await PDKDesignDatabaseSnapshotReader().readProcess(
                from: candidate, budget: PDKDatabaseReadBudget(maximumDocumentByteCount: 1)
            )
            Issue.record("Returned process payloads exceeded the cumulative byte budget.")
        } catch PDKDatabaseReadError.documentByteBudgetExceeded {}
        try await containerProvider.rewriteProcessPage(originalPage)
        corruptPage = originalPage
        corruptPage.documentByteCount -= 1
        try await containerProvider.rewriteProcessPage(corruptPage)
        do {
            _ = try await PDKDesignDatabaseSnapshotReader().readProcess(from: candidate, budget: exactBudget)
            Issue.record("An inconsistent declared byte count reached decoding.")
        } catch PDKDatabaseReadError.byteCountMismatch {}
        try await containerProvider.rewriteProcessPage(originalPage)
        corruptPage = originalPage
        corruptPage.payload = ByteString(repeating: 0, count: originalPage.payload.count)
        try await containerProvider.rewriteProcessPage(corruptPage)
        do {
            _ = try await PDKDesignDatabaseSnapshotReader().readProcess(from: candidate, budget: exactBudget)
            Issue.record("A corrupt process payload passed its exact facet root.")
        } catch PDKDatabaseReadError.facetRootMismatch {}
        try await containerProvider.rewriteProcessPage(originalPage)
        corruptPage = originalPage
        corruptPage.ordinal = 1
        try await containerProvider.rewriteProcessPage(corruptPage)
        do {
            _ = try await PDKDesignDatabaseSnapshotReader().readProcess(from: candidate, budget: exactBudget)
            Issue.record("A noncontiguous process document was accepted.")
        } catch PDKDatabaseReadError.nonContiguousPages {}
        try await containerProvider.rewriteProcessPage(originalPage)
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
        let retentionOperation = try DesignDatabaseOperationID(rawValue: "retain-pdk-process")
        let claimID = try DesignRevisionRetentionID(rawValue: "pdk-process-input")
        let reason = try DesignRevisionRetentionReason(rawValue: "exact-domain-input")
        let retention = DesignRevisionRetentionRequest(
            operationID: retentionOperation, claimID: claimID, revision: receipt.candidateRevision,
            reason: reason, evidenceDigest: document.facetRootDigest,
            requestDigest: try DesignRevisionRetentionDigest.retainingRequest(
                operationID: retentionOperation, claimID: claimID, revision: receipt.candidateRevision,
                reason: reason, evidenceDigest: document.facetRootDigest, using: SHA256ContentDigester()
            )
        )
        guard case .applied = try await handle.retain(retention) else {
            throw PDKDatabaseRuntimeTestFailure("The exact process retention was not applied.")
        }
        #expect(await handle.close() == .closed)
        #expect(await provider.close() == .closed)
        let reopenedProvider = DesignDatabaseRuntimeProvider(
            registration: registration, containerProvider: containerProvider,
            authorizationSubjectScopeID: subjectScopeID,
            creationRequestedAuthorization: DesignDatabaseAuthorizationGrantSet([.read]),
            authorizer: authorizer
        )
        let reopened = try await reopenedProvider.open(DesignDatabaseOpenRequest(
            locator: locator, expectedDatabaseID: databaseID,
            requiredFeatureCapabilities: capabilities,
            requestedAuthorization: DesignDatabaseAuthorizationGrantSet([.read])
        ))
        defer {
            _ = await reopened.close()
            _ = await reopenedProvider.close()
        }
        let current = try #require(await reopened.currentRetentionClaim(claimID: claimID))
        #expect(current.revision == receipt.candidateRevision)
        #expect(current.ownerSubjectScopeID == subjectScopeID)
        #expect(current.state == .active && current.generation == 1)
        let reopenedSnapshot = try await reopened.openSnapshot(at: current.revision)
        defer { _ = await reopenedSnapshot.close() }
        #expect(try await PDKDesignDatabaseSnapshotReader().readProcess(from: reopenedSnapshot, budget: exactBudget) == state)
        #expect(await reopenedSnapshot.close() == .closed)
        await authorizer.setReadAllowed(false)
        do {
            _ = try await reopened.openSnapshot(at: current.revision)
            Issue.record("A revoked read grant admitted a new exact snapshot.")
        } catch DesignDatabaseError.unauthorized {}
        #expect(await reopened.close() == .closed)
        #expect(await reopenedProvider.close() == .closed)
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
