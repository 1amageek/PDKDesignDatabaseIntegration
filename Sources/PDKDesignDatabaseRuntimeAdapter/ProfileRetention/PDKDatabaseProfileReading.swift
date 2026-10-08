import DesignDatabaseCore

public protocol PDKDatabaseProfileReading: Sendable {
    func readProfile(from snapshot: any DesignReadSnapshot, budget: PDKDatabaseReadBudget)
        async throws -> PDKDatabaseRetainedProfile?
}
