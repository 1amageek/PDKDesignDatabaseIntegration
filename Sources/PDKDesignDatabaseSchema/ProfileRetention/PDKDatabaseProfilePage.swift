import DatabaseKit
import DatabaseTypes

@Persistable
public struct PDKDatabaseProfilePage {
    #Directory<PDKDatabaseProfilePage>("design-database", "pdk-profile",
        \PDKDatabaseProfilePage.documentDigest, "pages", layer: .partition)
    public var id: String = ""
    public var ordinal: UInt64 = 0
    public var pageCount: UInt64 = 0
    public var documentByteCount: UInt64 = 0
    public var documentDigest: String = ""
    public var payload: ByteString = ByteString()
}
