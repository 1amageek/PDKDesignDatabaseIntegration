import CircuiteFoundation
import DesignDatabaseCore

public enum PDKDatabaseFacet: String, Sendable, Hashable, Codable, CaseIterable {
    case process = "pdk.process"

    public var designFacetID: DesignFacetID {
        get throws {
            try DesignFacetID(rawValue: rawValue)
        }
    }
}
