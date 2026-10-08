import CircuiteFoundation
import Foundation
import PDKCore
import PDKDiscovery
import PDKProfileAdmission
import PDKSourceCapture
import PDKSpiceProfileInspection
import Testing

struct ProfileDatabaseFixture {
    static let policy = "database.spice.profile.v1"
    let root: URL
    let request: PDKProfileAdmissionRequest
    let admitter: LocalPDKProfileAdmitter
    static func make(definitionRole: ArtifactRole = .input) async throws -> Self {
        let root = FileManager.default.temporaryDirectory.appending(path: "pdk-profile-db-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let rootID = try ArtifactRootID(rawValue: UUID().uuidString)
        let authorized = try PDKProfileAuthorizedRoot(rootID: rootID, rootURL: root)
        let access = try ArtifactAccessBudget(maximumPageByteCount: 4096, maximumTotalByteCount: 10_000_000,
            maximumPageCount: 10_000, maximumWorkUnitCount: 100_000_000, maximumDurationNanoseconds: 30_000_000_000)
        let budget = try PDKAdmissionBudget(limits: Dictionary(uniqueKeysWithValues:
            PDKAdmissionResourceDimension.allCases.map { ($0, UInt64(100_000_000)) }), maximumElapsedNanoseconds: 30_000_000_000)
        let owner = LocalPDKAdmissionResources(budget: budget); defer { owner.close() }
        try Data("* root\n.include \"child.sp\"\n.model m NMOS (level=1 vto=0.4)\n".utf8).write(to: root.appending(path: "root.sp"))
        try Data("* child\n.model n NMOS (level=1 vto=0.5)\n".utf8).write(to: root.appending(path: "child.sp"))
        var candidates: [PDKSpiceCandidateBinding] = [], bindings: [PDKProfileSourceBinding] = []
        for key in ["root", "child"] {
            let path = try ArtifactRelativePath(segments: [key + ".sp"])
            candidates.append(.init(sourceKey: key, assetID: key == "root" ? "model" : nil,
                logicalRoutes: [key + ".sp"], rootID: rootID, relativePath: path, budget: access,
                descriptor: .init(role: .input, kind: try ArtifactKind(rawValue: "pdk.spice"), format: .spice)))
            bindings.append(.init(sourceKey: key, logicalRoute: key + ".sp", rootID: rootID, relativePath: path, budget: access))
        }
        let graph = try await LocalPDKSpiceCandidateDiscoverer(policyIdentity: policy).discover(.init(roots: [authorized],
            sources: candidates, entries: [.init(sourceKey: "root", logicalRoute: "root.sp")], orderedSearchRoutes: []), resources: owner)
        defer { withExtendedLifetime(graph) {} }
        let rootSource = try #require(graph.sources.first { $0.source.sourceKey == "root" }).source
        let manifest = PDKManifest(processID: "p", version: "1", assets: [
            .init(assetID: "model", role: .model, path: "root.sp", kind: try ArtifactKind(rawValue: "spice"), format: .spice,
                sha256: rootSource.reference.digest.hexadecimalValue, byteCount: Int64(rootSource.reference.byteCount)),
            .init(assetID: "unused-optional", role: .model, path: "absent.sp", kind: try ArtifactKind(rawValue: "spice"), format: .spice, required: false)],
            crossViewMappings: [.init(mappingID: "models", view: .spice, assetID: "model", logicalNames: ["m"])])
        func write(_ data: Data, path: String, role: ArtifactRole, kind: String) async throws -> PDKProfileExactBinding {
            try data.write(to: root.appending(path: path))
            let relative = try ArtifactRelativePath(segments: [path])
            let capture = try await LocalPDKBoundedSourceCapturer().discover(descriptor: .init(role: role,
                kind: ArtifactKind(rawValue: kind), format: .json), rootURL: root, rootID: rootID,
                relativePath: relative, budget: access, resources: owner)
            return .init(reference: capture.reference, rootID: rootID, relativePath: relative, budget: access)
        }
        let manifestBinding = try await write(PDKManifestCodec.encode(manifest), path: "pdk.json", role: .input, kind: "pdk.technology")
        let requirement = try PDKViewRequirement(requirementID: "simulation", purposeID: "transient", view: .spice,
            role: .model, assetIDs: ["model"], cornerIDs: [], selectedSection: nil, isShared: true,
            allowsMultipleSources: false, demandedFactKinds: ["devices", "dependencyClosure"])
        let definition = try PDKProfileDefinition(profileID: "profile", manifestReference: manifestBinding.reference,
            processID: "p", version: "1", requiredCornerIDs: [], requirements: [requirement],
            sources: graph.sources.map(\.source), orderedSearchRoutes: [], dependencies: graph.dependencies,
            inspectionPolicyIdentity: policy, initialPreprocessingIdentity: graph.initialPreprocessingIdentity)
        let definitionBinding = try await write(PDKProfileCodec().encodeDefinition(definition), path: "profile.json", role: definitionRole, kind: "pdk.profile")
        let registration = try PDKProfileInspectorRegistration(format: .spice, parserIdentity: LocalPDKSpiceProfileInspector.parserIdentity,
            policyIdentity: policy, inspector: LocalPDKSpiceProfileInspector(policyIdentity: policy))
        return .init(root: root, request: .init(definition: definitionBinding, manifest: manifestBinding, roots: [authorized],
            sources: bindings, budget: budget, inspectionPolicyIdentity: policy), admitter: .init(inspectors: [registration]))
    }
    func resources() -> LocalPDKAdmissionResources { .init(budget: request.budget) }
    func remove() {
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record("Profile fixture cleanup failed: \(error)") }
    }
}
