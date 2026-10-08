import Database

struct ProfileDatabaseMonotonicClock: StorageMonotonicClock {
    private let origin = ContinuousClock.now
    var now: StorageInstant { .init(durationSinceReference: origin.duration(to: .now)) }
    func sleep(until deadline: StorageInstant) async throws(StorageClockError) {
        let duration = now.duration(to: deadline)
        guard duration > .zero else { return }
        do { try await Task.sleep(for: duration) }
        catch is CancellationError { throw .cancelled }
        catch { throw .unavailable }
    }
}
