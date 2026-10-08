import PDKCore
import PDKProfileAdmission

public protocol PDKDatabaseProfileReplaying: Sendable {
    func replay(_ retained: PDKDatabaseRetainedProfile, request: PDKProfileAdmissionRequest,
                resources: any PDKAdmissionResourceAccounting)
        async throws(PDKDatabaseProfileRuntimeError) -> AdmittedPDKProfile
}
