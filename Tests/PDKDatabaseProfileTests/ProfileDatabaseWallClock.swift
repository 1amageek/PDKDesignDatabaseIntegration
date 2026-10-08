import Database

struct ProfileDatabaseWallClock: WallClock {
    var now: Timestamp { .init(secondsSinceUnixEpoch: 1_700_000_000) }
}
