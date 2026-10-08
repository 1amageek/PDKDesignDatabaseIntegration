import PDKCore
import PDKProfileAdmission

public struct NativePDKDatabaseProfileReplayer: PDKDatabaseProfileReplaying {
    private let admitter: any PDKProfileAdmitting
    public init(admitter: any PDKProfileAdmitting) { self.admitter = admitter }
    public func replay(_ retained: PDKDatabaseRetainedProfile, request: PDKProfileAdmissionRequest,
                       resources: any PDKAdmissionResourceAccounting)
        async throws(PDKDatabaseProfileRuntimeError) -> AdmittedPDKProfile {
        do { try resources.check() } catch { throw .resource(error) }
        let claim = retained.state.claim
        guard request.definition.reference == claim.definitionReference,
              request.manifest.reference == claim.manifestReference,
              request.inspectionPolicyIdentity == claim.definition.inspectionPolicyIdentity else { throw .exactInputMismatch }
        let admitted: AdmittedPDKProfile
        do { admitted = try await admitter.admit(request, resources: resources) }
        catch { throw .admission(error) }
        do { guard try admitted.claim.matchesExactly(claim, resources: resources) else { throw PDKDatabaseProfileRuntimeError.claimMismatch } }
        catch let error as PDKDatabaseProfileRuntimeError { throw error }
        catch let error as PDKProfileValueError { throw .value(error) }
        catch { throw .claimMismatch }
        do { try resources.check() } catch { throw .resource(error) }
        return admitted
    }
}
