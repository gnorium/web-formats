import Foundation
@testable import JSONFormat
import JSONImportMapFormat
import JSONLDFormat
import WAMFormat
import XCTest

final class WebFormatsTests: XCTestCase {
  func testJSONNumberPreservesExactFiniteDoubleRoundTrip() throws {
    XCTAssertEqual(JSON.number(1.00000000001).format(), "1.00000000001")
    XCTAssertEqual((1.00000000001).format(), "1.00000000001")
    XCTAssertEqual(formatJSONNumberEmbedded(1.00000000001), "1.00000000001")

    let samples: [Double] = [
      0.0,
      -0.0,
      1.0,
      -1.0,
      10.0,
      100.0,
      0.5,
      0.25,
      0.1,
      0.2,
      0.3,
      1.00000000001,
      -1.00000000001,
      1.0.nextUp,
      1.0.nextDown,
      10.0.nextUp,
      10.0.nextDown,
      Double.pi,
      -Double.pi,
      2.718281828459045,
      1e-4,
      1e-5,
      1e-6,
      1e-7,
      1e-20,
      1e-100,
      1e-308,
      1e-323,
      1e15,
      1e16,
      1e20,
      1e100,
      1e308,
      9_007_199_254_740_991.0,
      9_007_199_254_740_992.0,
      9_007_199_254_740_994.0,
      0x1p-53,
      0x1p53,
      0x1p-1022,
      0x1p1023,
      0x1.0000000000001p0,
      0x1.fffffffffffffp-1,
      Double.leastNonzeroMagnitude,
      -Double.leastNonzeroMagnitude,
      Double.leastNormalMagnitude,
      Double.leastNormalMagnitude.nextDown,
      Double.greatestFiniteMagnitude,
      -Double.greatestFiniteMagnitude,
    ]

    for value in samples {
      let nativeFormatted = JSON.number(value).format()
      let embeddedFormatted = formatJSONNumberEmbedded(value)

      // Both formatters must round-trip bit-identically to the original Double.
      let nativeParsed = try XCTUnwrap(Double(nativeFormatted), "native failed for \(value): \(nativeFormatted)")
      XCTAssertEqual(
        nativeParsed.bitPattern, value.bitPattern,
        "native bitPattern mismatch for \(value): formatted as \(nativeFormatted)"
      )

      let embeddedParsed = try XCTUnwrap(
        Double(embeddedFormatted), "embedded failed for \(value): \(embeddedFormatted)")
      XCTAssertEqual(
        embeddedParsed.bitPattern, value.bitPattern,
        "embedded bitPattern mismatch for \(value): formatted as \(embeddedFormatted)"
      )

      // Both outputs must be valid RFC 8259 JSON numbers.
      let nativeJSON = try JSONSerialization.jsonObject(with: Data("[\(nativeFormatted)]".utf8)) as? [Any]
      XCTAssertEqual(nativeJSON?.count, 1, "invalid JSON from native formatter: \(nativeFormatted)")
      let embeddedJSON = try JSONSerialization.jsonObject(with: Data("[\(embeddedFormatted)]".utf8)) as? [Any]
      XCTAssertEqual(embeddedJSON?.count, 1, "invalid JSON from embedded formatter: \(embeddedFormatted)")
    }
  }

  func testJSONNonFiniteNumbersSerializeAsNull() {
    XCTAssertEqual(JSON.number(.nan).format(), "null")
    XCTAssertEqual(JSON.number(.infinity).format(), "null")
    XCTAssertEqual(JSON.number(-.infinity).format(), "null")
    XCTAssertEqual(Double.nan.format(), "null")
    XCTAssertEqual(Double.infinity.format(), "null")
    XCTAssertEqual((-Double.infinity).format(), "null")
    XCTAssertEqual(formatJSONNumberEmbedded(.nan), "null")
    XCTAssertEqual(formatJSONNumberEmbedded(.infinity), "null")
    XCTAssertEqual(formatJSONNumberEmbedded(-.infinity), "null")
  }

  func testJSONPreservesExactInt64Representation() {
    XCTAssertTrue(JSON.IntegerLiteralType.self == Int64.self)
    XCTAssertEqual(JSON.int(0).format(), "0")
    XCTAssertEqual(JSON.int(42).format(), "42")
    XCTAssertEqual(JSON.int(-42).format(), "-42")
    XCTAssertEqual(JSON.int(Int64.max).format(), "9223372036854775807")
    XCTAssertEqual(JSON.int(Int64.min).format(), "-9223372036854775808")

    // Values beyond 2^53 (and 32-bit Int) must stay exact through Int64 integer literal paths.
    let exactBigInt: JSON = 9_007_199_254_740_993
    let exactNegBigInt: JSON = -9_007_199_254_740_993
    let exactMaxInt: JSON = 9_223_372_036_854_775_807
    let exactMinInt: JSON = -9_223_372_036_854_775_808
    XCTAssertEqual(exactBigInt.format(), "9007199254740993")
    XCTAssertEqual(exactNegBigInt.format(), "-9007199254740993")
    XCTAssertEqual(exactMaxInt.format(), "9223372036854775807")
    XCTAssertEqual(exactMinInt.format(), "-9223372036854775808")
  }

  func testJSONAndJSONObjectDeduplicateDuplicateKeysLastWins() {
    let rawEnum = JSON.object([("a", 1), ("b", 2), ("a", 3)])
    XCTAssertEqual(rawEnum.format(), "{\"a\":3,\"b\":2}")

    let fromPairs = JSON([("a", 1), ("b", 2), ("a", 3)])
    XCTAssertEqual(fromPairs.format(), "{\"a\":3,\"b\":2}")

    let fromLiteral: JSON = ["a": 1, "b": 2, "a": 3]
    XCTAssertEqual(fromLiteral.format(), "{\"a\":3,\"b\":2}")

    let object = JSONObject([("a", 1), ("b", 2), ("a", 3)])
    XCTAssertEqual(object.pairs.count, 2)
    XCTAssertEqual(object.pairs[0].0, "a")
    XCTAssertEqual(object.pairs[0].1.format(), "3")
    XCTAssertEqual(object.pairs[1].0, "b")
    XCTAssertEqual(object.pairs[1].1.format(), "2")
    XCTAssertEqual(object.format(), "{\"a\":3,\"b\":2}")

    let literalObject: JSONObject = ["x": "first", "y": true, "x": "second"]
    XCTAssertEqual(literalObject.format(), "{\"x\":\"second\",\"y\":true}")
  }

  func testJSONLDLookupAndSerializationAgreeOnDuplicateKeys() throws {
    let ld: JSONLD = [
      .context: "https://old.example",
      .type: "Thing",
      .name: "First",
      .context: "https://schema.org",
      .type: "WebSite",
      .custom("name"): "Gnorium",
    ]

    XCTAssertEqual(ld.context, "https://schema.org")
    XCTAssertEqual(ld.type, "WebSite")
    XCTAssertEqual(ld[.name]?.format(), "\"Gnorium\"")
    XCTAssertEqual(ld.name?.format(), "\"Gnorium\"")

    let serialized = ld.format()
    XCTAssertEqual(
      serialized,
      "{\"@context\":\"https://schema.org\",\"@type\":\"WebSite\",\"name\":\"Gnorium\"}"
    )

    let parsed = try XCTUnwrap(
      JSONSerialization.jsonObject(with: Data(serialized.utf8)) as? [String: String]
    )
    XCTAssertEqual(parsed["@context"], ld.context)
    XCTAssertEqual(parsed["@type"], ld.type)
    XCTAssertEqual(parsed["name"], "Gnorium")

    // Overriding a string @context with an array @context must reflect in both
    // `context` (now nil because the winning value is not a String) and JSON output.
    let overridden = JSONLD(
      properties: .object([
        ("@context", .string("https://old.example")),
        ("@context", .array([.string("https://schema.org")])),
        ("nested", .object([("k", .int(1)), ("k", .int(2))])),
      ])
    )
    XCTAssertNil(overridden.context)
    XCTAssertEqual(overridden[.context]?.format(), "[\"https://schema.org\"]")
    XCTAssertEqual(
      overridden.format(),
      "{\"@context\":[\"https://schema.org\"],\"nested\":{\"k\":2}}"
    )
  }

  func testJSONImportMapDeduplicatesKeysAndEscapesScriptBoundaries() {
    let map = JSONImportMap(
      imports: [
        ("app", "/old.js"),
        ("util", "/util.js"),
        ("app", "/new.js"),
      ],
      integrity: [
        ("/new.js", "sha384-old"),
        ("/new.js", "sha384-new"),
      ]
    )
    XCTAssertEqual(
      map.format(),
      "{\"imports\":{\"app\":\"/new.js\",\"util\":\"/util.js\"},\"integrity\":{\"/new.js\":\"sha384-new\"}}"
    )
  }

  func testWAMFormatsManifestObject() throws {
    let manifest = WAM(name: "Gnorium", shortName: "Gnorium", startUrl: "/")
    let data = Data(manifest.format().utf8)
    let parsed = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: String])
    XCTAssertEqual(parsed["name"], "Gnorium")
    XCTAssertEqual(parsed["short_name"], "Gnorium")
    XCTAssertEqual(parsed["start_url"], "/")
  }
}
