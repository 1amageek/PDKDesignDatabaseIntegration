import CircuiteFoundation
import PDKCore

public struct PDKDatabaseProcessState: Sendable, Hashable, Codable {
    public static let currentSchemaVersion = 1

    public let schemaVersion: Int
    public let processID: String
    public let version: String
    public let displayName: String?
    public let manifestArtifact: ArtifactReference
    public let assets: [PDKDatabaseAssetIdentity]
    public let layers: [PDKLayerDefinition]
    public let devices: [PDKDeviceDefinition]
    public let corners: [PDKCornerDefinition]
    public let crossViewMappings: [PDKCrossViewMapping]
    public let metadata: [String: String]

    public init(
        manifest: PDKManifest,
        manifestArtifact: ArtifactReference,
        assetArtifacts: [String: ArtifactReference]
    ) throws(PDKDatabaseSchemaError) {
        let report = PDKManifestValidator().validate(manifest)
        guard report.isValid else {
            throw .invalidManifest(report.findings)
        }
        let declaredAssetIDs = Set(manifest.assets.map(\.assetID))
        let suppliedAssetIDs = Set(assetArtifacts.keys)
        let missing = declaredAssetIDs.subtracting(suppliedAssetIDs).sorted()
        let unexpected = suppliedAssetIDs.subtracting(declaredAssetIDs).sorted()
        guard missing.isEmpty else {
            throw .missingAssetArtifacts(missing)
        }
        guard unexpected.isEmpty else {
            throw .unexpectedAssetArtifacts(unexpected)
        }
        var identities: [PDKDatabaseAssetIdentity] = []
        identities.reserveCapacity(manifest.assets.count)
        for asset in manifest.assets {
            guard let content = assetArtifacts[asset.assetID] else {
                throw .missingAssetArtifacts([asset.assetID])
            }
            try Self.validate(content: content, for: asset)
            identities.append(
                PDKDatabaseAssetIdentity(
                    assetID: asset.assetID,
                    role: asset.role,
                    kind: asset.kind,
                    format: asset.format,
                    required: asset.required,
                    content: content,
                    cornerIDs: asset.cornerIDs,
                    metadata: asset.metadata
                )
            )
        }
        try Self.validateManifestArtifact(manifestArtifact)
        schemaVersion = Self.currentSchemaVersion
        processID = manifest.processID
        version = manifest.version
        displayName = manifest.displayName
        self.manifestArtifact = manifestArtifact
        assets = identities.sorted { $0.assetID < $1.assetID }
        layers = manifest.layers.map(Self.canonicalLayer).sorted {
            $0.layerID < $1.layerID
        }
        devices = manifest.devices.map(Self.canonicalDevice).sorted {
            $0.deviceID < $1.deviceID
        }
        corners = manifest.corners.map(Self.canonicalCorner).sorted {
            $0.cornerID < $1.cornerID
        }
        crossViewMappings = manifest.crossViewMappings.map(
            Self.canonicalMapping
        ).sorted {
            $0.mappingID < $1.mappingID
        }
        metadata = manifest.metadata
    }

    public func validationManifest() throws(PDKDatabaseSchemaError) -> PDKManifest {
        var validationAssets: [PDKAssetReference] = []
        validationAssets.reserveCapacity(assets.count)
        for asset in assets {
            guard let byteCount = Int64(exactly: asset.content.byteCount) else {
                throw PDKDatabaseSchemaError.assetByteCountOverflow(
                    assetID: asset.assetID
                )
            }
            validationAssets.append(
                PDKAssetReference(
                    assetID: asset.assetID,
                    role: asset.role,
                    path: "artifacts/\(asset.assetID)",
                    kind: asset.kind,
                    format: asset.format,
                    required: asset.required,
                    sha256: asset.content.digest.hexadecimalValue,
                    byteCount: byteCount,
                    cornerIDs: asset.cornerIDs,
                    metadata: asset.metadata
                )
            )
        }
        return PDKManifest(
            processID: processID,
            version: version,
            displayName: displayName,
            assets: validationAssets,
            layers: layers,
            devices: devices,
            corners: corners,
            crossViewMappings: crossViewMappings,
            metadata: metadata
        )
    }

    public func validate() throws(PDKDatabaseSchemaError) {
        guard schemaVersion == Self.currentSchemaVersion else {
            throw .unsupportedSchemaVersion(schemaVersion)
        }
        try Self.validateManifestArtifact(manifestArtifact)
        guard assets == assets.sorted(by: { $0.assetID < $1.assetID }),
              layers == layers.map(Self.canonicalLayer).sorted(by: {
                  $0.layerID < $1.layerID
              }),
              devices == devices.map(Self.canonicalDevice).sorted(by: {
                  $0.deviceID < $1.deviceID
              }),
              corners == corners.map(Self.canonicalCorner).sorted(by: {
                  $0.cornerID < $1.cornerID
              }),
              crossViewMappings == crossViewMappings.map(
                  Self.canonicalMapping
              ).sorted(by: {
                  $0.mappingID < $1.mappingID
              }) else {
            throw .nonCanonicalOrdering
        }
        let validationManifest = try validationManifest()
        let report = PDKManifestValidator().validate(validationManifest)
        guard report.isValid else {
            throw .invalidManifest(report.findings)
        }
        for asset in assets {
            guard asset.content.byteCount <= UInt64(Int64.max) else {
                throw .assetByteCountOverflow(assetID: asset.assetID)
            }
            guard let source = validationManifest.assets.first(where: {
                $0.assetID == asset.assetID
            }) else {
                throw .missingAssetArtifacts([asset.assetID])
            }
            try Self.validate(content: asset.content, for: source)
        }
    }

    private static func validateManifestArtifact(
        _ artifact: ArtifactReference
    ) throws(PDKDatabaseSchemaError) {
        guard artifact.descriptor.role == .input,
              artifact.descriptor.format == .json,
              artifact.descriptor.kind.rawValue == "pdk.technology" else {
            throw .invalidManifestArtifactDescriptor
        }
    }

    private static func validate(
        content: ArtifactReference,
        for asset: PDKAssetReference
    ) throws(PDKDatabaseSchemaError) {
        guard content.byteCount <= UInt64(Int64.max) else {
            throw .assetByteCountOverflow(assetID: asset.assetID)
        }
        let expectedKind = asset.kind.rawValue.hasPrefix("pdk.")
            ? asset.kind.rawValue
            : "pdk.\(asset.kind.rawValue.lowercased())"
        guard content.descriptor.role == .input,
              content.descriptor.kind.rawValue == expectedKind,
              content.descriptor.format.rawValue == asset.format.rawValue.lowercased() else {
            throw .assetDescriptorMismatch(assetID: asset.assetID)
        }
        if let sha256 = asset.sha256,
           content.digest.hexadecimalValue != sha256.lowercased() {
            throw .assetDigestMismatch(assetID: asset.assetID)
        }
        if let byteCount = asset.byteCount {
            guard byteCount >= 0,
                  let expected = UInt64(exactly: byteCount),
                  content.byteCount == expected else {
                throw .assetByteCountMismatch(assetID: asset.assetID)
            }
        }
    }

    private static func canonicalLayer(
        _ layer: PDKLayerDefinition
    ) -> PDKLayerDefinition {
        PDKLayerDefinition(
            layerID: layer.layerID,
            name: layer.name,
            number: layer.number,
            purpose: layer.purpose,
            isRoutingLayer: layer.isRoutingLayer,
            aliases: sortedUnique(layer.aliases),
            minimumWidth: layer.minimumWidth,
            minimumSpacing: layer.minimumSpacing
        )
    }

    private static func canonicalDevice(
        _ device: PDKDeviceDefinition
    ) -> PDKDeviceDefinition {
        let recognition = device.extractionRecognition.map {
            PDKExtractionRecognition(
                layerIDs: sortedUnique($0.layerIDs),
                markerNames: sortedUnique($0.markerNames),
                extractorKeys: sortedUnique($0.extractorKeys)
            )
        }
        return PDKDeviceDefinition(
            deviceID: device.deviceID,
            modelName: device.modelName,
            terminals: device.terminals.sorted {
                ($0.order, $0.name) < ($1.order, $1.name)
            },
            extractionRecognition: recognition,
            parameterNames: sortedUnique(device.parameterNames),
            aliases: sortedUnique(device.aliases)
        )
    }

    private static func canonicalCorner(
        _ corner: PDKCornerDefinition
    ) -> PDKCornerDefinition {
        PDKCornerDefinition(
            cornerID: corner.cornerID,
            pvt: corner.pvt,
            rcCorner: corner.rcCorner,
            electromigrationCorner: corner.electromigrationCorner,
            reliabilityCorner: corner.reliabilityCorner,
            assetIDs: sortedUnique(corner.assetIDs),
            viewMappings: corner.viewMappings
        )
    }

    private static func canonicalMapping(
        _ mapping: PDKCrossViewMapping
    ) -> PDKCrossViewMapping {
        PDKCrossViewMapping(
            mappingID: mapping.mappingID,
            view: mapping.view,
            assetID: mapping.assetID,
            logicalNames: sortedUnique(mapping.logicalNames),
            physicalNames: sortedUnique(mapping.physicalNames),
            layerIDs: sortedUnique(mapping.layerIDs),
            deviceIDs: sortedUnique(mapping.deviceIDs),
            cornerIDs: sortedUnique(mapping.cornerIDs)
        )
    }

    private static func sortedUnique(_ values: [String]) -> [String] {
        Array(Set(values)).sorted()
    }
}
