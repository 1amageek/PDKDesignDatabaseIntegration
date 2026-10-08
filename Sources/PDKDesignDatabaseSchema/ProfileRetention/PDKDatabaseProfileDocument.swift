import CircuiteFoundation
import CircuiteFoundationCrypto
import DatabaseTypes
import DatabaseTypesFoundation
import Foundation

public struct PDKDatabaseProfileDocument: Sendable {
    public let canonicalData: Data
    public let rootDigest: ContentDigest
    public let pages: [PDKDatabaseProfilePage]
    public init(state: PDKDatabaseProfileState) throws {
        try self.init(validatedData: PDKDatabaseProfileCodec.encode(state))
    }
    /// Only runtime-authenticated validated capsule restoration calls this path.
    public init(validatedData: Data) throws {
        guard !validatedData.isEmpty,
              validatedData.count <= PDKDatabaseProfileSchema.defaultMaximumDocumentByteCount else {
            throw PDKDatabaseProfileError.documentBoundExceeded
        }
        canonicalData = validatedData
        rootDigest = try SHA256ContentDigester().digest(data: validatedData)
        let size = PDKDatabaseProfileSchema.pageByteCount
        let count = (validatedData.count - 1) / size + 1
        let owner = ByteString(retaining: validatedData)
        var pages: [PDKDatabaseProfilePage] = []; pages.reserveCapacity(count)
        for index in 0..<count {
            let ordinal = UInt64(index), value = String(ordinal)
            let lower = index * size, upper = min(validatedData.count, lower + size)
            pages.append(.init(id: String(repeating: "0", count: 20 - value.count) + value,
                ordinal: ordinal, pageCount: UInt64(count), documentByteCount: UInt64(validatedData.count),
                documentDigest: rootDigest.hexadecimalValue, payload: owner[lower..<upper]))
        }
        self.pages = pages
    }
}
