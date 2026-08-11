import CircuiteFoundation
import Foundation
import PDKCore
import Testing
@testable import PDKDesignDatabaseSchema

@Suite("PDK DesignDatabase schema")
struct PDKDesignDatabaseSchemaTests {
    @Test("canonical PDK state excludes asset locations")
    func canonicalStateExcludesLocations() throws {
        let fixture = try makePDKFixture()
        let state = try PDKDatabaseProcessState(
            manifest: fixture.manifest,
            manifestArtifact: fixture.manifestArtifact,
            assetArtifacts: fixture.assetArtifacts
        )

        let data = try PDKDatabaseCanonicalCodec.encode(state)
        let object = try #require(
            JSONSerialization.jsonObject(with: data) as? [String: Any]
        )
        let assets = try #require(object["assets"] as? [[String: Any]])

        #expect(assets.count == 1)
        #expect(assets[0]["path"] == nil)
        #expect(assets[0]["locator"] == nil)
        #expect(try PDKDatabaseCanonicalCodec.decode(data) == state)
    }

    @Test("every declared PDK asset requires an exact content identity")
    func missingAssetIdentityIsRejected() throws {
        let fixture = try makePDKFixture()

        #expect(throws: PDKDatabaseSchemaError.self) {
            try PDKDatabaseProcessState(
                manifest: fixture.manifest,
                manifestArtifact: fixture.manifestArtifact,
                assetArtifacts: [:]
            )
        }
    }

    @Test("noncanonical JSON is rejected on import")
    func nonCanonicalEncodingIsRejected() throws {
        let fixture = try makePDKFixture()
        let state = try PDKDatabaseProcessState(
            manifest: fixture.manifest,
            manifestArtifact: fixture.manifestArtifact,
            assetArtifacts: fixture.assetArtifacts
        )
        let canonical = try PDKDatabaseCanonicalCodec.encode(state)
        let object = try JSONSerialization.jsonObject(with: canonical)
        let nonCanonical = try JSONSerialization.data(
            withJSONObject: object,
            options: [.prettyPrinted]
        )

        #expect(throws: PDKDatabaseSchemaError.self) {
            try PDKDatabaseCanonicalCodec.decode(nonCanonical)
        }
    }

    @Test("set-like PDK semantics have stable canonical bytes")
    func setLikeSemanticsHaveStableCanonicalBytes() throws {
        let fixture = try makePDKFixture()
        var forward = fixture.manifest
        forward.layers[0].aliases = ["METAL1", "M1_ALT"]
        forward.devices[0] = PDKDeviceDefinition(
            deviceID: "nmos",
            modelName: "nmos_model",
            terminals: [
                PDKDeviceTerminal(name: "D", role: .output, order: 0),
                PDKDeviceTerminal(name: "G", role: .input, order: 1),
            ],
            extractionRecognition: PDKExtractionRecognition(
                layerIDs: ["metal1"],
                markerNames: ["active", "poly"],
                extractorKeys: ["device", "model"]
            ),
            parameterNames: ["width", "length"],
            aliases: ["nfet", "nmos"]
        )
        forward.corners[0].assetIDs = ["layers"]
        forward.crossViewMappings[0].logicalNames = ["nmos", "nfet"]
        forward.crossViewMappings[0].physicalNames = ["NMOS", "NFET"]
        forward.crossViewMappings[0].deviceIDs = ["nmos"]
        forward.crossViewMappings[0].cornerIDs = ["tt"]

        var reversed = forward
        reversed.layers[0].aliases.reverse()
        reversed.devices[0].terminals.reverse()
        reversed.devices[0].extractionRecognition?.markerNames.reverse()
        reversed.devices[0].extractionRecognition?.extractorKeys.reverse()
        reversed.devices[0].parameterNames.reverse()
        reversed.devices[0].aliases.reverse()
        reversed.crossViewMappings[0].logicalNames.reverse()
        reversed.crossViewMappings[0].physicalNames.reverse()

        let forwardState = try PDKDatabaseProcessState(
            manifest: forward,
            manifestArtifact: fixture.manifestArtifact,
            assetArtifacts: fixture.assetArtifacts
        )
        let reversedState = try PDKDatabaseProcessState(
            manifest: reversed,
            manifestArtifact: fixture.manifestArtifact,
            assetArtifacts: fixture.assetArtifacts
        )

        #expect(forwardState == reversedState)
        #expect(
            try PDKDatabaseCanonicalCodec.encode(forwardState)
                == PDKDatabaseCanonicalCodec.encode(reversedState)
        )
    }
}

struct PDKFixture {
    let manifest: PDKManifest
    let manifestArtifact: ArtifactReference
    let assetArtifacts: [String: ArtifactReference]
}

func makePDKFixture() throws -> PDKFixture {
    let asset = PDKAssetReference(
        assetID: "layers",
        role: .layerMap,
        path: "layers.json",
        kind: .technology,
        format: .json
    )
    let manifest = PDKManifest(
        processID: "fixture-process",
        version: "1.0.0",
        assets: [asset],
        layers: [
            PDKLayerDefinition(
                layerID: "metal1",
                name: "M1",
                number: 10,
                purpose: .metal,
                isRoutingLayer: true
            ),
        ],
        devices: [
            PDKDeviceDefinition(
                deviceID: "nmos",
                modelName: "nmos_model",
                terminals: [
                    PDKDeviceTerminal(name: "D", role: .output, order: 0),
                ]
            ),
        ],
        corners: [
            PDKCornerDefinition(
                cornerID: "tt",
                pvt: PDKPVTCondition(
                    process: PDKProcessCorner(name: "tt", nominal: true),
                    voltage: 1.8,
                    temperatureCelsius: 25
                )
            ),
        ],
        crossViewMappings: [
            PDKCrossViewMapping(
                mappingID: "layer-map",
                view: .layerMap,
                assetID: "layers",
                layerIDs: ["metal1"]
            ),
        ]
    )
    return PDKFixture(
        manifest: manifest,
        manifestArtifact: try artifact(
            hexadecimalByte: "1a",
            byteCount: 100,
            kind: "pdk.technology",
            format: .json
        ),
        assetArtifacts: [
            "layers": try artifact(
                hexadecimalByte: "2b",
                byteCount: 200,
                kind: "pdk.technology",
                format: .json
            ),
        ]
    )
}

private func artifact(
    hexadecimalByte: String,
    byteCount: UInt64,
    kind: String,
    format: ArtifactFormat
) throws -> ArtifactReference {
    try ArtifactReference(
        digest: ContentDigest(
            algorithm: .sha256,
            hexadecimalValue: String(repeating: hexadecimalByte, count: 32)
        ),
        byteCount: byteCount,
        descriptor: ArtifactDescriptor(
            role: .input,
            kind: ArtifactKind(rawValue: kind),
            format: format
        )
    )
}
