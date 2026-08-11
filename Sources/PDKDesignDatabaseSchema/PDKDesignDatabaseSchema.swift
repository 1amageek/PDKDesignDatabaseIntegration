import CircuiteFoundation
import DesignDatabaseCore

public enum PDKDesignDatabaseSchema {
    public static let adapterVersion = "1.0.0"
    public static let bindingManifest = """
    lsi.pdk-design-database-schema/v1
    entity=PDKDatabaseFacetPage
    directory=design-database/pdk-facets/{facetID}/{documentDigest}/pages
    fields=id,facetID,ordinal,pageCount,documentByteCount,documentDigest,payload
    facets=pdk.process
    canonicalAssets=content-identity-without-locator
    pageByteCount=65536
    """

    public static var schemaID: DesignSchemaID {
        get throws {
            try DesignSchemaID(rawValue: "lsi.pdk-design")
        }
    }
}
