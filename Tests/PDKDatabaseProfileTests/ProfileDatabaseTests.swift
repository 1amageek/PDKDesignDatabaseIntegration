import CircuiteFoundation
import CircuiteFoundationCrypto
import Database
import DesignDatabaseCore
import DesignDatabaseRuntime
import Foundation
import PDKCore
import PDKDesignDatabaseSchema
import PDKDesignDatabaseRuntimeAdapter
import PDKProfileAdmission
import Testing

@Suite(.timeLimit(.minutes(1)))
struct ProfileDatabaseTests {
    @Test func canonicalGraphRoundtripAndStrictPayload() async throws {
        let fixture = try await ProfileDatabaseFixture.make(); defer { fixture.remove() }
        let owner = fixture.resources(); defer { owner.close() }
        let admitted = try await fixture.admitter.admit(fixture.request, resources: owner)
        let state = try PDKDatabaseProfileState(claim: admitted.claim)
        let data = try PDKDatabaseProfileCodec.encode(state)
        let decoded = try PDKDatabaseProfileCodec.decode(data)
        #expect(try decoded.claim.matchesExactly(admitted.claim, resources: owner))
        #expect(decoded.claim.dependencies.count == 1)
        #expect(decoded.claim.sourceClosure.count == 2)
        #expect(!decoded.claim.sourceClosure.contains { $0.assetID == "unused-optional" })
        let selectedRoot = try #require(admitted.claim.sourceClosure.first { $0.assetID == "model" })
        #expect(throws: PDKDatabaseSchemaError.self) {
            try PDKDatabaseProcessState(manifest: admitted.manifest.manifest,
                manifestArtifact: admitted.claim.manifestReference, assetArtifacts: ["model": selectedRoot.reference])
        }
        let text = String(decoding: data, as: UTF8.self)
        for invalid in ["{\"extra\":0," + text.dropFirst(), "{\"schemaVersion\":1," + text.dropFirst(),
                        text.replacingOccurrences(of: "\"schemaVersion\":1", with: "\"schemaVersion\":99")] {
            #expect(throws: PDKDatabaseProfileError.self) { try PDKDatabaseProfileCodec.decode(Data(invalid.utf8)) }
        }
        #expect(throws: PDKDatabaseProfileError.documentBoundExceeded) {
            try PDKDatabaseProfileCodec.decode(data, maximumByteCount: data.count - 1)
        }
    }
    @Test func outputRoleRemainsUnsupportedWithoutRelabel() async throws {
        let fixture = try await ProfileDatabaseFixture.make(definitionRole: .output); defer { fixture.remove() }
        let owner = fixture.resources(); defer { owner.close() }
        let admitted = try await fixture.admitter.admit(fixture.request, resources: owner)
        #expect(admitted.claim.definitionReference.descriptor.role == .output)
        #expect(throws: PDKDatabaseProfileError.unsupportedDescriptor(fixture.request.definition.reference)) {
            try PDKDatabaseProfileState(claim: admitted.claim)
        }
        let databaseID = try DesignDatabaseID(high: 65, low: 66)
        let base = DesignRevisionReference(databaseID: databaseID, revisionID: DesignRevisionID(high: 0, low: 1))
        let segment = try DesignMutationPlanSegmentID(rawValue: "refused-output")
        let digest = admitted.claim.definitionReference.digest
        #expect(throws: PDKDatabaseProfileError.unsupportedDescriptor(fixture.request.definition.reference)) {
            try NativePDKDatabaseProfileIngester().compile(admitted: admitted, sourceBindings: admitted.claim.sourceClosure,
                segmentID: segment, databaseID: databaseID, baseRevision: base, designSchemaBundleDigest: digest,
                dependencyRootDigest: digest, semanticDependencyGraphDigest: digest, sourceEvidenceDigest: digest, resources: owner)
        }
        #expect(admitted.claim.definitionReference == fixture.request.definition.reference)
    }
    @Test func persistentReopenReplayAndBindingRefusals() async throws {
        let fixture = try await ProfileDatabaseFixture.make(); defer { fixture.remove() }
        let resources = fixture.resources(); defer { resources.close() }
        let admitted = try await fixture.admitter.admit(fixture.request, resources: resources)
        let registration = try DesignDatabaseRuntimeRegistrationBuilder().build(schemaVersion: Schema.Version(1, 0, 0),
            contributions: [PDKDesignDatabaseRuntimeAdapter().contribution(), PDKDatabaseProfileRuntimeAdapter().contribution()])
        let container = ProfileSQLiteContainerProvider(path: fixture.root.appending(path: "database.sqlite").path)
        let locator = try DesignDatabaseLocator(namespace: "profiles", segments: ["persistent"])
        let databaseID = try DesignDatabaseID(high: 61, low: 62)
        let scope = try DesignAuthorizationSubjectScopeID(high: 63, low: 64)
        func provider() -> DesignDatabaseRuntimeProvider {
            .init(registration: registration, containerProvider: container, authorizationSubjectScopeID: scope,
                creationRequestedAuthorization: DesignDatabaseAuthorizationGrantSet([.read, .proposeCandidate, .inspectOwnOperationOutcome]),
                authorizer: ProfileDatabaseAuthorizer())
        }
        let runtime = provider()
        let genesis = try DesignDatabaseRuntimeGenesisRequest(locator: locator, databaseID: databaseID,
            genesisRevisionID: DesignRevisionID(high: 0, low: 1), authorizationSubjectScopeID: scope,
            operationID: DesignDatabaseOperationID(rawValue: "create"), declaredFeatureCapabilities: DesignCapabilitySet([]),
            initialSchemaBundle: registration.designSchemaBundle, registrationDigest: registration.registrationDigest)
        let handle = try await runtime.create(.init(locator: locator, databaseID: databaseID,
            genesisRevisionID: genesis.genesisRevisionID, operationID: genesis.operationID,
            initialSchemaBundle: registration.designSchemaBundle, declaredFeatureCapabilities: genesis.declaredFeatureCapabilities,
            requestDigest: genesis.requestDigest))
        let snapshot = try await handle.openSnapshot(at: handle.genesisRevision)
        func compile(_ bindings: [PDKProfileSource]) throws -> DesignMutationPlan {
            try NativePDKDatabaseProfileIngester().compile(admitted: admitted, sourceBindings: bindings,
                segmentID: DesignMutationPlanSegmentID(rawValue: "profile"), databaseID: databaseID,
                baseRevision: snapshot.revision, designSchemaBundleDigest: snapshot.designSchemaBundleDigest,
                dependencyRootDigest: snapshot.dependencyRootDigest, semanticDependencyGraphDigest: snapshot.semanticDependencyGraphDigest,
                sourceEvidenceDigest: admitted.claim.definitionReference.digest, resources: resources)
        }
        do {
            let sources = admitted.claim.sourceClosure
            do { _ = try compile(Array(sources.dropLast())); Issue.record("Missing binding accepted") }
            catch PDKDatabaseProfileRuntimeError.missingBinding {}
            do { _ = try compile(sources + [sources[0]]); Issue.record("Duplicate binding accepted") }
            catch PDKDatabaseProfileRuntimeError.duplicateBinding {}
            let extra = try PDKProfileSource(sourceKey: "extra", assetID: nil, reference: sources[0].reference, logicalRoutes: ["extra.sp"])
            do { _ = try compile(sources + [extra]); Issue.record("Extra binding accepted") }
            catch PDKDatabaseProfileRuntimeError.unexpectedBinding {}
            let conflicting = try PDKProfileSource(sourceKey: sources[0].sourceKey, assetID: sources[0].assetID,
                reference: sources[0].reference, logicalRoutes: ["wrong.sp"])
            do { _ = try compile([conflicting] + Array(sources.dropFirst())); Issue.record("Conflicting binding accepted") }
            catch PDKDatabaseProfileRuntimeError.conflictingBinding {}
            let plan = try compile(sources)
            #expect(plan.segments.first?.schemaID == (try PDKDatabaseProfileSchema.schemaID))
            let operation = try DesignDatabaseOperationID(rawValue: "publish-profile")
            let submission = DesignCommitSubmission(operationID: operation, plan: plan,
                requestDigest: try DesignMutationPlanDigest.request(operationID: operation, planDigest: plan.planDigest, using: SHA256ContentDigester()))
            let receipt: DesignCommitReceipt
            switch try await handle.submit(submission) {
            case .committed(let value): receipt = value
            case .rejected, .outcomeUnknown: throw ProfileDatabaseTestError.notCommitted
            }
            #expect(try await handle.resolve(.named(.main)) == handle.genesisRevision)
            #expect(await snapshot.close() == .closed)
            #expect(await handle.close() == .closed)
            #expect(await runtime.close() == .closed)
            let reopenedRuntime = provider()
            let reopened = try await reopenedRuntime.open(.init(locator: locator, expectedDatabaseID: databaseID,
                requiredFeatureCapabilities: DesignCapabilitySet([]), requestedAuthorization: DesignDatabaseAuthorizationGrantSet([.read])))
            do {
                let candidate = try await reopened.openSnapshot(at: receipt.candidateRevision)
                do {
                    let retained = try #require(await NativePDKDatabaseProfileReader().readProfile(from: candidate, budget: PDKDatabaseReadBudget()))
                    let retainedByteCount = try PDKDatabaseProfileCodec.encode(retained.state).count
                    do {
                        _ = try await NativePDKDatabaseProfileReader().readProfile(
                            from: candidate, budget: PDKDatabaseReadBudget(maximumDocumentByteCount: retainedByteCount - 1)
                        )
                        Issue.record("A retained profile exceeded its caller document budget")
                    } catch PDKDatabaseReadError.documentByteBudgetExceeded {}
                    let boundedRetained = try #require(await NativePDKDatabaseProfileReader().readProfile(
                        from: candidate, budget: PDKDatabaseReadBudget(maximumDocumentByteCount: retainedByteCount)
                    ))
                    #expect(boundedRetained.revision == retained.revision)
                    #expect(boundedRetained.facetRootDigest == retained.facetRootDigest)
                    #expect(boundedRetained.state == retained.state)
                    #expect(retained.revision == receipt.candidateRevision)
                    #expect(try retained.state.claim.matchesExactly(admitted.claim, resources: resources))
                    #expect(try await PDKDesignDatabaseSnapshotReader().readProcess(from: candidate, budget: PDKDatabaseReadBudget()) == nil)
                    let replayResources = fixture.resources(); defer { replayResources.close() }
                    var replay: AdmittedPDKProfile? = try await NativePDKDatabaseProfileReplayer(admitter: fixture.admitter)
                        .replay(retained, request: fixture.request, resources: replayResources)
                    #expect(replay?.claim == admitted.claim)
                    #expect(replay?.sourceInputs.count == 2)
                    let retainedOwner = replay
                    replay = nil
                    #expect(retainedOwner?.definitionSource.reference == fixture.request.definition.reference)
                    let accounting = try replayResources.snapshot()
                    #expect(accounting.dimensions.contains {
                        if $0.dimension == .liveOwnedBytes, case .live(let current, _) = $0.usage { return current > 0 }
                        return false
                    })
                    try Data("* changed\n.model n NMOS (level=1 vto=0.9)\n".utf8).write(to: fixture.root.appending(path: "child.sp"))
                    let changedResources = fixture.resources(); defer { changedResources.close() }
                    do {
                        _ = try await NativePDKDatabaseProfileReplayer(admitter: fixture.admitter)
                            .replay(retained, request: fixture.request, resources: changedResources)
                        Issue.record("Reopened claim adopted changed included source")
                    } catch PDKDatabaseProfileRuntimeError.admission {}
                    let wrongInput = PDKProfileAdmissionRequest(definition: fixture.request.manifest,
                        manifest: fixture.request.manifest, roots: fixture.request.roots, sources: fixture.request.sources,
                        budget: fixture.request.budget, inspectionPolicyIdentity: fixture.request.inspectionPolicyIdentity)
                    let mismatchResources = fixture.resources(); defer { mismatchResources.close() }
                    do {
                        _ = try await NativePDKDatabaseProfileReplayer(admitter: fixture.admitter)
                            .replay(retained, request: wrongInput, resources: mismatchResources)
                        Issue.record("Replay accepted another definition reference")
                    } catch PDKDatabaseProfileRuntimeError.exactInputMismatch {}
                    #expect(await candidate.close() == .closed)
                } catch { _ = await candidate.close(); throw error }
                #expect(await reopened.close() == .closed)
                #expect(await reopenedRuntime.close() == .closed)
            } catch { _ = await reopened.close(); _ = await reopenedRuntime.close(); throw error }
        } catch { _ = await snapshot.close(); _ = await handle.close(); _ = await runtime.close(); throw error }
    }
}
