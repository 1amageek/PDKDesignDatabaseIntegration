import CircuiteFoundation
import Database
import DesignDatabaseCore
import DesignDatabaseRuntime
import PDKDesignDatabaseSchema

struct PDKDatabaseProfilePreparedMutation: DesignDatabaseRuntimePreparedMutation {
    let segmentID: DesignMutationPlanSegmentID
    let pages: [PDKDatabaseProfilePage]
    let facetRootDigest: ContentDigest
    let changeContributionDigest: ContentDigest
    var writeCount: UInt64 { UInt64(pages.count) }
    func immutableWriteIdentity(at index: UInt64) throws(DesignDatabaseRuntimePreparedMutationError)
        -> DesignDatabaseRuntimeImmutableWriteIdentity {
        guard let index = Int(exactly: index), pages.indices.contains(index) else {
            throw .invalidImmutableWriteIndex(index: index, writeCount: writeCount)
        }
        return try PDKDatabaseProfileRuntimeAdapter.identity(pages[index])
    }
    func stageImmutableWrite(at index: UInt64, to transaction: any DatabaseTransactionWriting) async throws {
        guard let offset = Int(exactly: index), pages.indices.contains(offset) else {
            throw DesignDatabaseRuntimePreparedMutationError.invalidImmutableWriteIndex(index: index, writeCount: writeCount)
        }
        let page = pages[offset]
        var partition = DirectoryPath<PDKDatabaseProfilePage>()
        partition.set(PDKDatabaseProfilePage.fields.documentDigest, to: page.documentDigest)
        if let existing = try await transaction.fetch(PDKDatabaseProfilePage.self, identifiedBy: page.id, in: partition) {
            guard existing.ordinal == page.ordinal, existing.pageCount == page.pageCount,
                  existing.documentByteCount == page.documentByteCount, existing.documentDigest == page.documentDigest,
                  existing.payload == page.payload else { throw PDKDatabaseProfileError.nonCanonicalPayload }
            return
        }
        try await transaction.save(page, precondition: .none)
    }
}
