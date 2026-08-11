import DesignDatabaseCore
import DesignDatabaseRuntime
import PDKDesignDatabaseSchema

public struct PDKDesignDatabaseSnapshotReader:
    PDKDesignDatabaseReading,
    Sendable
{
    public init() {}

    public func readProcess(
        from snapshot: any DesignReadSnapshot,
        budget: PDKDatabaseReadBudget
    ) async throws -> PDKDatabaseProcessState? {
        let facetID = try PDKDatabaseFacet.process.designFacetID
        guard let expectedRoot = snapshot.facetRoots.first(where: {
            $0.facetID == facetID
        })?.digest else {
            return nil
        }
        guard let runtimeSnapshot = snapshot as? DesignDatabaseRuntimeSnapshot else {
            throw PDKDatabaseReadError.unsupportedSnapshotImplementation
        }
        return try await runtimeSnapshot.withRuntimeReads(
            maximumReadCount: try budget.runtimeReadCount
        ) { reads in
            try await PDKDatabaseRuntimeProcessReader().read(
                expectedRoot: expectedRoot,
                from: reads,
                budget: budget
            )
        }
    }
}
