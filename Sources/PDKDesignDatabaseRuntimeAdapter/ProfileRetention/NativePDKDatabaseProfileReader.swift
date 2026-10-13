import CircuiteFoundation
import CircuiteFoundationCrypto
import Database
import DatabaseTypesFoundation
import DesignDatabaseCore
import DesignDatabaseRuntime
import Foundation
import PDKDesignDatabaseSchema

public struct NativePDKDatabaseProfileReader: PDKDatabaseProfileReading {
    public init() {}
    public func readProfile(from snapshot: any DesignReadSnapshot, budget: PDKDatabaseReadBudget)
        async throws -> PDKDatabaseRetainedProfile? {
        let facetID = try PDKDatabaseProfileSchema.facetID
        guard let runtime = snapshot as? DesignDatabaseRuntimeSnapshot else { throw PDKDatabaseReadError.unsupportedSnapshotImplementation }
        return try await runtime.withRuntimeReads(maximumReadCount: budget.runtimeReadCount) { reads in
            guard let root = snapshot.facetRoots.first(where: { $0.facetID == facetID })?.digest else { return nil }
            var partition = DirectoryPath<PDKDatabaseProfilePage>()
            partition.set(PDKDatabaseProfilePage.fields.documentDigest, to: root.hexadecimalValue)
            var pages: [PDKDatabaseProfilePage] = [], continuation: DatabaseScanContinuation?
            var payloadByteCount = 0
            repeat {
                let page = try await reads.scan(PDKDatabaseProfilePage.self, in: partition, after: continuation, limit: budget.pageFetchLimit)
                guard page.items.count <= budget.maximumPageCount - pages.count else {
                    throw PDKDatabaseReadError.pageBudgetExceeded(limit: budget.maximumPageCount)
                }
                for item in page.items {
                    _ = try budget.documentCapacity(item.documentByteCount)
                    payloadByteCount = try budget.addingPayloadBytes(item.payload.count, to: payloadByteCount)
                }
                pages.append(contentsOf: page.items); continuation = page.continuation
            } while continuation != nil
            guard let first = pages.first else { throw PDKDatabaseReadError.missingFacetPages }
            let ordered = pages.sorted { $0.ordinal < $1.ordinal }
            guard first.documentByteCount <= UInt64(PDKDatabaseProfileSchema.defaultMaximumDocumentByteCount),
                  first.pageCount == UInt64(ordered.count) else { throw PDKDatabaseReadError.inconsistentPageMetadata }
            let capacity = try budget.documentCapacity(first.documentByteCount)
            guard payloadByteCount == capacity else {
                throw PDKDatabaseReadError.byteCountMismatch(expected: first.documentByteCount, actual: UInt64(payloadByteCount))
            }
            for (index, page) in ordered.enumerated() {
                guard page.ordinal == UInt64(index), page.pageCount == first.pageCount,
                      page.documentByteCount == first.documentByteCount, page.documentDigest == root.hexadecimalValue,
                      page.payload.count <= PDKDatabaseProfileSchema.pageByteCount else {
                    throw PDKDatabaseReadError.inconsistentPageMetadata
                }
            }
            var data = Data(); data.reserveCapacity(capacity)
            for page in ordered {
                page.payload.withUnsafeBytes { data.append($0.bindMemory(to: UInt8.self)) }
            }
            guard UInt64(data.count) == first.documentByteCount else {
                throw PDKDatabaseReadError.byteCountMismatch(expected: first.documentByteCount, actual: UInt64(data.count))
            }
            let digest = try SHA256ContentDigester().digest(data: data)
            guard digest == root else { throw PDKDatabaseReadError.facetRootMismatch(expected: root, actual: digest) }
            return PDKDatabaseRetainedProfile(revision: snapshot.revision, facetRootDigest: root,
                state: try PDKDatabaseProfileCodec.decode(data))
        }
    }
}
