import DesignDatabaseCore
import PDKDesignDatabaseSchema

public protocol PDKDesignDatabaseReading: Sendable {
    func readProcess(
        from snapshot: any DesignReadSnapshot,
        budget: PDKDatabaseReadBudget
    ) async throws -> PDKDatabaseProcessState?
}
