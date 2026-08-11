import CircuiteFoundation
import CircuiteFoundationCrypto
import Database
import DatabaseTypesFoundation
import DesignDatabaseRuntime
import Foundation
import PDKDesignDatabaseSchema

public struct PDKDatabaseRuntimeProcessReader: Sendable {
    public init() {}

    public func read(
        expectedRoot: ContentDigest,
        from reads: DesignDatabaseRuntimeReadSnapshot,
        budget: PDKDatabaseReadBudget
    ) async throws -> PDKDatabaseProcessState {
        var partition = DirectoryPath<PDKDatabaseFacetPage>()
        partition.set(
            PDKDatabaseFacetPage.fields.facetID,
            to: PDKDatabaseFacet.process.rawValue
        )
        partition.set(
            PDKDatabaseFacetPage.fields.documentDigest,
            to: expectedRoot.hexadecimalValue
        )
        var pages: [PDKDatabaseFacetPage] = []
        pages.reserveCapacity(min(budget.maximumPageCount, budget.pageFetchLimit))
        var continuation: DatabaseScanContinuation?
        repeat {
            let page = try await reads.scan(
                PDKDatabaseFacetPage.self,
                in: partition,
                after: continuation,
                limit: budget.pageFetchLimit
            )
            pages.append(contentsOf: page.items)
            guard pages.count <= budget.maximumPageCount else {
                throw PDKDatabaseReadError.pageBudgetExceeded(
                    limit: budget.maximumPageCount
                )
            }
            continuation = page.continuation
        } while continuation != nil
        return try decode(pages: pages, expectedRoot: expectedRoot)
    }

    private func decode(
        pages: [PDKDatabaseFacetPage],
        expectedRoot: ContentDigest
    ) throws -> PDKDatabaseProcessState {
        guard let first = pages.first else {
            throw PDKDatabaseReadError.missingFacetPages
        }
        let ordered = pages.sorted { $0.ordinal < $1.ordinal }
        guard first.pageCount == UInt64(ordered.count),
              ordered.allSatisfy({ page in
                  page.facetID == PDKDatabaseFacet.process.rawValue
                      && page.pageCount == first.pageCount
                      && page.documentByteCount == first.documentByteCount
                      && page.documentDigest == first.documentDigest
              }) else {
            throw PDKDatabaseReadError.inconsistentPageMetadata
        }
        for (index, page) in ordered.enumerated() {
            guard page.ordinal == UInt64(index) else {
                throw PDKDatabaseReadError.nonContiguousPages
            }
        }
        guard let capacity = Int(exactly: first.documentByteCount) else {
            throw PDKDatabaseReadError.inconsistentPageMetadata
        }
        var data = Data()
        data.reserveCapacity(capacity)
        for page in ordered {
            page.payload.withUnsafeBytes { bytes in
                data.append(bytes.bindMemory(to: UInt8.self))
            }
        }
        guard let actualByteCount = UInt64(exactly: data.count),
              actualByteCount == first.documentByteCount else {
            throw PDKDatabaseReadError.byteCountMismatch(
                expected: first.documentByteCount,
                actual: UInt64(data.count)
            )
        }
        let actualRoot = try SHA256ContentDigester().digest(data: data)
        guard actualRoot == expectedRoot else {
            throw PDKDatabaseReadError.facetRootMismatch(
                expected: expectedRoot,
                actual: actualRoot
            )
        }
        do {
            return try PDKDatabaseCanonicalCodec.decode(data)
        } catch let error {
            throw PDKDatabaseReadError.decodeFailed(error)
        }
    }
}
