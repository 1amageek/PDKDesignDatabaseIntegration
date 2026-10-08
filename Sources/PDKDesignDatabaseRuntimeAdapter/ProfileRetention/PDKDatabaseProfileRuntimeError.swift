import PDKCore
import PDKDesignDatabaseSchema
import PDKProfileAdmission

public enum PDKDatabaseProfileRuntimeError: Error, Sendable {
    case profile(PDKDatabaseProfileError)
    case missingBinding(String)
    case duplicateBinding(String)
    case unexpectedBinding(String)
    case conflictingBinding(String)
    case exactInputMismatch
    case claimMismatch
    case resource(PDKAdmissionResourceError)
    case value(PDKProfileValueError)
    case admission(PDKProfileAdmissionError)
}
