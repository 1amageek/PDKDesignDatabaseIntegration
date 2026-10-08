import Database
import DesignDatabaseCore
import DesignDatabaseRuntime

/// Per-test prepared public SQLite facade; no storage-engine access.
struct ProfileSQLiteContainerProvider: DesignDatabaseRuntimeContainerProviding {
    let path: String
    func openContainer(for locator: DesignDatabaseLocator, registration: DesignDatabaseRuntimeRegistrationBundle)
        async throws(DesignDatabaseRuntimeError) -> DBContainer {
        do {
            return try await DBContainer.sqlite(for: registration.schema, path: path,
                monotonicClock: ProfileDatabaseMonotonicClock(), wallClock: ProfileDatabaseWallClock(),
                runtimeConfiguration: registration.runtimeConfiguration, security: .disabled)
        } catch { throw .containerProviderFailed(reason: "Profile SQLite test bootstrap failed") }
    }
}
