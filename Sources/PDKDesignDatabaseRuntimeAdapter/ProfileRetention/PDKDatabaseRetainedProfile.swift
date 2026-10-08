import CircuiteFoundation
import PDKDesignDatabaseSchema

/// Exact database scope plus canonical claim; no admission authority is encoded.
public struct PDKDatabaseRetainedProfile: Sendable {
    public let revision: DesignRevisionReference
    public let facetRootDigest: ContentDigest
    public let state: PDKDatabaseProfileState
    public init(revision: DesignRevisionReference, facetRootDigest: ContentDigest, state: PDKDatabaseProfileState) {
        self.revision = revision; self.facetRootDigest = facetRootDigest; self.state = state
    }
}
