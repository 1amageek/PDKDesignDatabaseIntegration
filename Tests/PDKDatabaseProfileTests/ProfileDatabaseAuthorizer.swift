import CircuiteFoundation
import DesignDatabaseCore

struct ProfileDatabaseAuthorizer: DesignDatabaseAuthorizing {
    func authorizeRequestedGrants(_ requestedGrants: DesignDatabaseAuthorizationGrantSet,
        for subjectScopeID: DesignAuthorizationSubjectScopeID) async throws(DesignDatabaseError) -> DesignDatabaseAuthorizationGrantSet { requestedGrants }
    func authorize(_ grant: DesignDatabaseAuthorizationGrant, for subjectScopeID: DesignAuthorizationSubjectScopeID) async throws(DesignDatabaseError) {}
}
