import Foundation

/// Native canonical database coding; this is not the PDK source intake decoder.
public enum PDKDatabaseProfileCodec {
    public static func encode(_ state: PDKDatabaseProfileState,
        maximumByteCount: Int = PDKDatabaseProfileSchema.defaultMaximumDocumentByteCount)
        throws(PDKDatabaseProfileError) -> Data {
        guard maximumByteCount > 0 else { throw .invalidBound }
        try state.validate()
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let data: Data
        do { data = try encoder.encode(state) } catch { throw .encodingFailed }
        guard data.count <= maximumByteCount else { throw .documentBoundExceeded }
        return data
    }
    public static func decode(_ data: Data,
        maximumByteCount: Int = PDKDatabaseProfileSchema.defaultMaximumDocumentByteCount)
        throws(PDKDatabaseProfileError) -> PDKDatabaseProfileState {
        guard maximumByteCount > 0 else { throw .invalidBound }
        guard data.count <= maximumByteCount else { throw .documentBoundExceeded }
        let state: PDKDatabaseProfileState
        do { state = try JSONDecoder().decode(PDKDatabaseProfileState.self, from: data) }
        catch let error as PDKDatabaseProfileError { throw error }
        catch { throw .decodingFailed }
        try state.validate()
        guard try encode(state, maximumByteCount: maximumByteCount) == data else { throw .nonCanonicalPayload }
        return state
    }
}
