import Database
import DesignDatabaseRuntime
import PDKDesignDatabaseSchema

extension PDKDatabaseProfileRuntimeAdapter: DesignDatabaseRuntimePhysicalWriteReclaimer {
    public var storageType: String { "PDKDesignDatabaseSchema.PDKDatabaseProfilePage.v1" }
    public func deleteImmutableWrite(_ identity: DesignDatabaseRuntimeImmutableWriteIdentity,
        from transaction: any DatabaseTransactionWriting) async throws(DesignDatabaseRuntimePhysicalWriteReclaimerError) {
        let components = try DesignDatabaseRuntimePhysicalWriteDeletion.requirePartitionComponents(identity,
            storageType: storageType, count: 1)
        var partition = DirectoryPath<PDKDatabaseProfilePage>()
        partition.set(PDKDatabaseProfilePage.fields.documentDigest, to: components[0])
        try await DesignDatabaseRuntimePhysicalWriteDeletion.delete(identity, model: PDKDatabaseProfilePage.self,
            identifiedBy: identity.modelID, in: partition, expectedIdentity: Self.identity, from: transaction)
    }
    static func identity(_ page: PDKDatabaseProfilePage) throws(DesignDatabaseRuntimePreparedMutationError)
        -> DesignDatabaseRuntimeImmutableWriteIdentity {
        try .init(storageType: "PDKDesignDatabaseSchema.PDKDatabaseProfilePage.v1",
            partitionComponents: [page.documentDigest], modelID: page.id)
    }
}
