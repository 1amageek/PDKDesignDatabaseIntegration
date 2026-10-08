import CircuiteFoundation
import DesignDatabaseCore

public enum PDKDatabaseProfileSchema {
    public static let version = SchemaVersion.v1
    public static let adapterVersion = "1.0.0"
    public static let pageByteCount = PDKDatabaseCanonicalDocument.defaultPageByteCount
    public static let defaultMaximumDocumentByteCount = pageByteCount * 4_096
    public static let bindingManifest = """
    lsi.pdk-profile-schema/v1
    entity=PDKDatabaseProfilePage
    directory=design-database/pdk-profile/{documentDigest}/pages
    fields=id,ordinal,pageCount,documentByteCount,documentDigest,payload
    facet=pdk.profile
    document=profile-state-v1-with-Core-PDKProfileClaim
    descriptors=input-only
    pageByteCount=65536
    """
    public static var schemaID: DesignSchemaID { get throws { try .init(rawValue: "lsi.pdk-profile") } }
    public static var facetID: DesignFacetID { get throws { try .init(rawValue: "pdk.profile") } }
}
