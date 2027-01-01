import Foundation
import JSONFormat
import JSONImportMapFormat
import JSONLDFormat
import WAMFormat
import XCTest

final class WebFormatsDeterminismAndWAMTests: XCTestCase {
  // MARK: - WASI32-safe 64-bit JSON integer literals

  func testJSONIntegerLiteralTypeIsInt64AndPreservesExact64BitValues() {
    XCTAssertTrue(JSON.IntegerLiteralType.self == Int64.self)

    let exactBeyondFloat53: JSON = 9_007_199_254_740_993
    let exactNegativeBeyondFloat53: JSON = -9_007_199_254_740_993
    let exactInt64Max: JSON = 9_223_372_036_854_775_807
    let exactInt64Min: JSON = -9_223_372_036_854_775_808
    let explicitLiteralInit = JSON(integerLiteral: Int64(9_007_199_254_740_993))

    if case .int(let value) = exactBeyondFloat53 {
      XCTAssertEqual(value, 9_007_199_254_740_993)
    } else {
      XCTFail("Expected .int case for 9007199254740993, got \(exactBeyondFloat53.format())")
    }

    XCTAssertEqual(exactBeyondFloat53.format(), "9007199254740993")
    XCTAssertEqual(exactNegativeBeyondFloat53.format(), "-9007199254740993")
    XCTAssertEqual(exactInt64Max.format(), "9223372036854775807")
    XCTAssertEqual(exactInt64Min.format(), "-9223372036854775808")
    XCTAssertEqual(explicitLiteralInit.format(), "9007199254740993")

    let container: JSON = [
      "big": 9_007_199_254_740_993,
      "bounds": [-9_223_372_036_854_775_808, 9_223_372_036_854_775_807],
    ]
    XCTAssertEqual(
      container.format(),
      #"{"big":9007199254740993,"bounds":[-9223372036854775808,9223372036854775807]}"#
    )
  }

  // MARK: - Deterministic UTF-8 byte-ordered Dictionary serialization

  func testFastStringDictionarySerializationIsDeterministicUTF8ByteOrder() {
    let nfd = "e\u{0301}"
    let nfc = "\u{00E9}"

    let pairs: [(String, JSON)] = [
      ("🚀", 9),
      ("ल", 8),
      ("α", 7),
      ("z", 6),
      ("a", 4),
      ("aa", 5),
      ("B", 3),
      ("\\a", 2),
      ("\"a", 1),
      ("", 0),
      (nfc, 11),
      (nfd, 10),
    ]

    let expected =
      #"{"":0,"\"a":1,"B":3,"\\a":2,"a":4,"aa":5,"\#(nfd)":10,"z":6,"\#(nfc)":11,"α":7,"ल":8,"🚀":9}"#

    // Build dictionaries from multiple insertion permutations and verify byte-identical output.
    var forward: [FastString: JSON] = [:]
    for (k, v) in pairs { forward[FastString(k)] = v }

    var reversed: [FastString: JSON] = [:]
    for (k, v) in pairs.reversed() { reversed[FastString(k)] = v }

    var interleaved: [FastString: JSON] = [:]
    for index in stride(from: 0, to: pairs.count, by: 2) {
      interleaved[FastString(pairs[index].0)] = pairs[index].1
    }
    for index in stride(from: 1, to: pairs.count, by: 2) {
      interleaved[FastString(pairs[index].0)] = pairs[index].1
    }

    XCTAssertEqual(Array(forward.format().utf8), Array(expected.utf8))
    XCTAssertEqual(Array(reversed.format().utf8), Array(expected.utf8))
    XCTAssertEqual(Array(interleaved.format().utf8), Array(expected.utf8))
    XCTAssertEqual(Array(formatJSON(forward).utf8), Array(expected.utf8))

    // Verify nested [FastString: [FastString: JSON]] determinism and empty dictionary formatting.
    let empty: [FastString: JSON] = [:]
    XCTAssertEqual(empty.format(), "{}")

    let nestedA: [FastString: [FastString: JSON]] = [
      "z": ["b": 2, "a": 1],
      "a": ["y": 20, "x": 10],
    ]
    let nestedB: [FastString: [FastString: JSON]] = [
      "a": ["x": 10, "y": 20],
      "z": ["a": 1, "b": 2],
    ]
    XCTAssertEqual(nestedA.format(), #"{"a":{"x":10,"y":20},"z":{"a":1,"b":2}}"#)
    XCTAssertEqual(nestedB.format(), nestedA.format())

    // Verify FastString Comparable matches exact UTF-8 byte order (including NFC vs NFD).
    XCTAssertTrue(FastString(nfd) < FastString(nfc))
    XCTAssertNotEqual(FastString(nfd), FastString(nfc))
    XCTAssertTrue(FastString("B") < FastString("a"))
  }

  func testExplicitlyOrderedTupleAndArrayAPIsPreserveCallerOrder() {
    let orderedJSON = JSON.object([("z", 1), ("a", 2), ("m", 3)])
    XCTAssertEqual(orderedJSON.format(), #"{"z":1,"a":2,"m":3}"#)

    let orderedObject = JSONObject([("z", 1), ("a", 2), ("m", 3)])
    XCTAssertEqual(orderedObject.format(), #"{"z":1,"a":2,"m":3}"#)

    let orderedLD: JSONLD = [
      .name: "Gnorium",
      .context: "https://schema.org",
      .type: "WebSite",
    ]
    XCTAssertEqual(
      orderedLD.format(),
      #"{"name":"Gnorium","@context":"https://schema.org","@type":"WebSite"}"#
    )

    let orderedImportMap = JSONImportMap(
      imports: [("zeta", "/z.js"), ("alpha", "/a.js")],
      integrity: [("/z.js", "sha384-z"), ("/a.js", "sha384-a")]
    )
    XCTAssertEqual(
      orderedImportMap.format(),
      #"{"imports":{"zeta":"/z.js","alpha":"/a.js"},"integrity":{"/z.js":"sha384-z","/a.js":"sha384-a"}}"#
    )
  }

  func testWAMRelatedApplicationsSerializationIsByteStableAcrossDictionaryPermutations() throws {
    let rawA = """
      {
        "name": "Gnorium",
        "related_applications": [
          {
            "fingerprints": [{"value": "AA:BB", "type": "sha256_cert"}],
            "id": "org.gnorium.app",
            "url": "https://play.google.com/store/apps/details?id=org.gnorium.app",
            "min_version": "1.2",
            "platform": "play"
          }
        ]
      }
      """
    let rawB = """
      {
        "related_applications": [
          {
            "platform": "play",
            "min_version": "1.2",
            "url": "https://play.google.com/store/apps/details?id=org.gnorium.app",
            "id": "org.gnorium.app",
            "fingerprints": [{"type": "sha256_cert", "value": "AA:BB"}]
          }
        ],
        "name": "Gnorium"
      }
      """

    let dictA = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(rawA.utf8)) as? [String: Any])
    let dictB = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(rawB.utf8)) as? [String: Any])

    let formattedA = WAM(dict: dictA).format()
    let formattedB = WAM(dict: dictB).format()
    let expected =
      #"{"name":"Gnorium","related_applications":[{"platform":"play","url":"https://play.google.com/store/apps/details?id=org.gnorium.app","id":"org.gnorium.app","min_version":"1.2","fingerprints":[{"type":"sha256_cert","value":"AA:BB"}]}]}"#

    XCTAssertEqual(formattedA, expected)
    XCTAssertEqual(formattedB, expected)
  }

  // MARK: - WAM enum ASCII whitespace trimming and ASCII lowercasing

  func testWAMEnumsStripASCIIWhitespaceAndApplyASCIILowercase() throws {
    let manifest = WAM(dict: [
      "display": " STANDALONE ",
      "dir": "RTL",
      "orientation": "Portrait",
    ])
    XCTAssertEqual(manifest.display, .standalone)
    XCTAssertEqual(manifest.dir, .rtl)
    XCTAssertEqual(manifest.orientation, .portrait)

    let serialized = manifest.format()
    let parsed = try XCTUnwrap(
      JSONSerialization.jsonObject(with: Data(serialized.utf8)) as? [String: Any]
    )
    XCTAssertEqual(parsed["display"] as? String, "standalone")
    XCTAssertEqual(parsed["dir"] as? String, "rtl")
    XCTAssertEqual(parsed["orientation"] as? String, "portrait")

    // Verify all 5 ASCII whitespace bytes (\t, \n, \u{0C}, \r, space) and hyphenated values.
    let allWhitespace = WAM(dict: [
      "display": "\t\n\u{0C}\r Minimal-UI \r\n\t\u{0C}",
      "dir": "\u{0C} Auto\r\n",
      "orientation": "\tLANDSCAPE-PRIMARY\u{0C} ",
    ])
    XCTAssertEqual(allWhitespace.display, .minimalUi)
    XCTAssertEqual(allWhitespace.dir, .auto)
    XCTAssertEqual(allWhitespace.orientation, .landscapePrimary)

    // Non-ASCII whitespace (NBSP, EM SPACE), internal spaces, and Unicode case lookalikes must fail.
    let rejected = WAM(dict: [
      "display": "\u{00A0}standalone",
      "dir": "\u{2003}rtl",
      "orientation": "portrait primary",
    ])
    XCTAssertNil(rejected.display)
    XCTAssertNil(rejected.dir)
    XCTAssertNil(rejected.orientation)

    let nonASCIICase = WAM(dict: [
      "display": "\u{017F}tandalone",
      "dir": "lt\u{0280}",
      "orientation": "portra\u{0130}t",
    ])
    XCTAssertNil(nonASCIICase.display)
    XCTAssertNil(nonASCIICase.dir)
    XCTAssertNil(nonASCIICase.orientation)
  }

  // MARK: - Typed related_applications and nested fingerprints

  func testWAMPreservesRelatedApplicationsWithNestedFingerprintsAndValidatesRequiredFields() throws {
    let rawJSON = """
      {
        "name": "Gnorium",
        "related_applications": [
          {
            "platform": "play",
            "id": "org.gnorium.android",
            "fingerprints": [
              {"type": "sha256_cert", "value": "59:5C:88:65:FF:C4:E8:20"},
              "malformed-entry",
              {"type": "sha256_cert"},
              {"value": "missing-type"},
              {"type": "sha256_cert", "value": "   "},
              {"type": "sha1_cert", "value": "11:22:33"}
            ]
          },
          {
            "platform": "itunes",
            "url": "https://apps.apple.com/app/id123456789",
            "fingerprints": "not-an-array"
          },
          {
            "platform": "windows",
            "fingerprints": [{"type": "sha256_cert", "value": "AA:BB"}]
          },
          {
            "id": "missing.platform"
          },
          {
            "platform": "   ",
            "id": "blank.platform"
          },
          {
            "platform": "play",
            "id": "   ",
            "url": ""
          },
          {
            "platform": "play",
            "id": 42
          }
        ]
      }
      """

    let decoded = try XCTUnwrap(
      JSONSerialization.jsonObject(with: Data(rawJSON.utf8)) as? [String: Any]
    )
    let firstPass = WAM(dict: decoded)
    let apps = try XCTUnwrap(firstPass.relatedApplications)
    XCTAssertEqual(apps.count, 2)

    let expectedAndroidApp = try XCTUnwrap(
      WAM.RelatedApplication(
        platform: "play",
        id: "org.gnorium.android",
        fingerprints: [
          try XCTUnwrap(WAM.Fingerprint(type: "sha256_cert", value: "59:5C:88:65:FF:C4:E8:20")),
          try XCTUnwrap(WAM.Fingerprint(type: "sha1_cert", value: "11:22:33")),
        ]
      )
    )
    let expectedAppleApp = try XCTUnwrap(
      WAM.RelatedApplication(
        platform: "itunes",
        url: "https://apps.apple.com/app/id123456789"
      )
    )
    XCTAssertEqual(apps[0], expectedAndroidApp)
    XCTAssertEqual(apps[1], expectedAppleApp)

    // Verify JSON round-trip preserves related applications and nested fingerprints identically.
    let serialized = firstPass.format()
    let reparsed = try XCTUnwrap(
      JSONSerialization.jsonObject(with: Data(serialized.utf8)) as? [String: Any]
    )
    let secondPass = WAM(dict: reparsed)
    XCTAssertEqual(secondPass.relatedApplications, firstPass.relatedApplications)

    // Verify programmatic initialization with fingerprints serializes and parses cleanly.
    let programmaticApp = try XCTUnwrap(
      WAM.RelatedApplication(
        platform: "play",
        url: "https://play.google.com/store/apps/details?id=org.gnorium",
        id: "org.gnorium",
        fingerprints: [
          try XCTUnwrap(WAM.Fingerprint(type: "sha256_cert", value: "DE:AD:BE:EF"))
        ]
      )
    )
    let programmatic = WAM(relatedApplications: [programmaticApp])
    let progReparsed = try XCTUnwrap(
      JSONSerialization.jsonObject(with: Data(programmatic.format().utf8)) as? [String: Any]
    )
    XCTAssertEqual(WAM(dict: progReparsed).relatedApplications, programmatic.relatedApplications)
  }

  func testWAMTypedRelatedApplicationAndFingerprintInitializersRejectInvalidEntries() throws {
    // Typed RelatedApplication requires a nonblank platform and at least one nonblank url or id.
    XCTAssertNil(WAM.RelatedApplication(platform: "play"))
    XCTAssertNil(WAM.RelatedApplication(platform: "play", url: "", id: ""))
    XCTAssertNil(WAM.RelatedApplication(platform: "play", url: "   ", id: "\t\r\n"))
    XCTAssertNil(WAM.RelatedApplication(platform: "", id: "org.gnorium"))
    XCTAssertNil(WAM.RelatedApplication(platform: "   ", url: "https://example.com/app"))

    // Typed Fingerprint requires nonblank type and value.
    XCTAssertNil(WAM.Fingerprint(type: "", value: "AA:BB"))
    XCTAssertNil(WAM.Fingerprint(type: "   ", value: "AA:BB"))
    XCTAssertNil(WAM.Fingerprint(type: "sha256_cert", value: ""))
    XCTAssertNil(WAM.Fingerprint(type: "sha256_cert", value: " \t\n "))

    // Optional blank fields and empty fingerprints normalize identically to WAM(dict:).
    let normalized = try XCTUnwrap(
      WAM.RelatedApplication(
        platform: "play",
        url: "   ",
        id: "org.gnorium",
        minVersion: "\t\n",
        fingerprints: []
      )
    )
    XCTAssertEqual(normalized.platform, "play")
    XCTAssertNil(normalized.url)
    XCTAssertEqual(normalized.id, "org.gnorium")
    XCTAssertNil(normalized.minVersion)
    XCTAssertNil(normalized.fingerprints)

    let wam = WAM(relatedApplications: [normalized])
    let serialized = wam.format()
    XCTAssertEqual(serialized, #"{"related_applications":[{"platform":"play","id":"org.gnorium"}]}"#)
    let decoded = try XCTUnwrap(
      JSONSerialization.jsonObject(with: Data(serialized.utf8)) as? [String: Any]
    )
    XCTAssertEqual(WAM(dict: decoded).relatedApplications, wam.relatedApplications)
  }

  // MARK: - Strict Boolean validation for prefer_related_applications

  func testWAMPreferRelatedApplicationsRejectsNumericValuesAndAcceptsOnlyBooleans() throws {
    let jsonCases: [(String, Bool?)] = [
      (#"{"prefer_related_applications": true}"#, true),
      (#"{"prefer_related_applications": false}"#, false),
      (#"{"prefer_related_applications": 1}"#, nil),
      (#"{"prefer_related_applications": 0}"#, nil),
      (#"{"prefer_related_applications": 2}"#, nil),
      (#"{"prefer_related_applications": 1.0}"#, nil),
      (#"{"prefer_related_applications": 0.0}"#, nil),
      (#"{"prefer_related_applications": "true"}"#, nil),
      (#"{"prefer_related_applications": null}"#, nil),
    ]

    for (rawJSON, expected) in jsonCases {
      let decoded = try XCTUnwrap(
        JSONSerialization.jsonObject(with: Data(rawJSON.utf8)) as? [String: Any]
      )
      let wam = WAM(dict: decoded)
      XCTAssertEqual(wam.preferRelatedApplications, expected, "Failed for JSON: \(rawJSON)")
      if let expectedBool = expected {
        XCTAssertEqual(
          wam.format(),
          "{\"prefer_related_applications\":\(expectedBool ? "true" : "false")}"
        )
      } else {
        XCTAssertEqual(wam.format(), "{}")
      }
    }

    // Also verify direct Swift dictionary values and explicit NSNumber wrappers.
    XCTAssertEqual(WAM(dict: ["prefer_related_applications": true]).preferRelatedApplications, true)
    XCTAssertEqual(WAM(dict: ["prefer_related_applications": false]).preferRelatedApplications, false)
    XCTAssertEqual(
      WAM(dict: ["prefer_related_applications": NSNumber(value: true)]).preferRelatedApplications,
      true
    )
    XCTAssertEqual(
      WAM(dict: ["prefer_related_applications": NSNumber(value: false)]).preferRelatedApplications,
      false
    )
    XCTAssertNil(WAM(dict: ["prefer_related_applications": 1]).preferRelatedApplications)
    XCTAssertNil(WAM(dict: ["prefer_related_applications": 0]).preferRelatedApplications)
    XCTAssertNil(WAM(dict: ["prefer_related_applications": 1.0]).preferRelatedApplications)
    XCTAssertNil(WAM(dict: ["prefer_related_applications": NSNumber(value: 1)]).preferRelatedApplications)
    XCTAssertNil(WAM(dict: ["prefer_related_applications": NSNumber(value: 0)]).preferRelatedApplications)
    XCTAssertNil(
      WAM(dict: ["prefer_related_applications": NSNumber(value: Int8(1))]).preferRelatedApplications
    )
  }
}
