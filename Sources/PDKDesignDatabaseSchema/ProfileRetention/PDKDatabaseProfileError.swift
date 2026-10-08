import CircuiteFoundation
import PDKCore

public enum PDKDatabaseProfileError: Error, Sendable, Equatable {
    case unsupportedSchema(Int)
    case unsupportedDescriptor(ArtifactReference)
    case invalidBound
    case documentBoundExceeded
    case encodingFailed
    case decodingFailed
    case nonCanonicalPayload
    case resource(PDKAdmissionResourceError)
}
