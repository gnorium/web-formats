import Foundation
import JSONFormat
import XCTest

final class Wave38JSONFormattingTests: XCTestCase {
  // MARK: - Finding #26: Iterative Linear-Time JSON.format() & deduplicatingObjectKeys()

  func testDeeplyNestedArraysFormatLinearlyWithoutRecursion() {
    let depth = 5_000
    var nested: JSON = .null
    for _ in 0..<depth {
      nested = .array([nested])
    }

    let clock = ContinuousClock()
    let start = clock.now
    let formatted = nested.format()
    let elapsed = clock.now - start

    let expected = String(repeating: "[", count: depth) + "null" + String(repeating: "]", count: depth)
    XCTAssertLessThan(elapsed, Duration.milliseconds(500), "5,000-level nested array formatting took \(elapsed)")
    XCTAssertEqual(formatted, expected)
    XCTAssertEqual(nested.deduplicatingObjectKeys().format(), expected)
  }

  func testDeeplyNestedObjectsFormatAndDeduplicateWithoutStackOverflow() {
    let depth = 5_000
    var nested: JSON = .null
    for _ in 0..<depth {
      nested = .object([("a", nested)])
    }

    let expected = String(repeating: "{\"a\":", count: depth) + "null" + String(repeating: "}", count: depth)

    let clock = ContinuousClock()
    let start = clock.now
    let formatted = nested.format()
    let deduped = nested.deduplicatingObjectKeys()
    let elapsed = clock.now - start

    XCTAssertLessThan(elapsed, Duration.milliseconds(500), "5,000-level nested object format + dedup took \(elapsed)")
    XCTAssertEqual(formatted, expected)
    XCTAssertEqual(deduped.format(), expected)

    // Verify duplicate keys are resolved at every level down to depth 5,000.
    var nestedWithDuplicates: JSON = .int(42)
    for level in 0..<depth {
      nestedWithDuplicates = .object([
        ("a", .int(Int64(level))),
        ("a", nestedWithDuplicates),
      ])
    }

    let dedupedDuplicates = nestedWithDuplicates.deduplicatingObjectKeys()
    var cursor = dedupedDuplicates
    for level in 0..<depth {
      guard case .object(let pairs) = cursor else {
        XCTFail("Expected .object at level \(level)")
        return
      }
      XCTAssertEqual(pairs.count, 1, "Expected deduplicated single key at level \(level)")
      XCTAssertEqual(pairs[0].0, "a")
      cursor = pairs[0].1
    }
    if case .int(let leaf) = cursor {
      XCTAssertEqual(leaf, 42)
    } else {
      XCTFail("Expected leaf .int(42), got \(cursor.format())")
    }

    let expectedDup = String(repeating: "{\"a\":", count: depth) + "42" + String(repeating: "}", count: depth)
    XCTAssertEqual(nestedWithDuplicates.format(), expectedDup)
    XCTAssertEqual(dedupedDuplicates.format(), expectedDup)
  }

  func testComplexMixedStructureProducesByteExactRFC8259JSON() throws {
    let escapedKey = "escaped\"key\\1"
    let escapedValue = "quote\"slash\\nl\ncr\rtab\tbs\u{08}ff\u{0C}nul\u{00}us\u{1F}utf8:लंगर"

    let complex: JSON = .object([
      ("dup", .object([("stale", .string("should-be-dropped"))])),
      ("emptyArr", .array([])),
      ("emptyObj", .object([])),
      (escapedKey, .string(escapedValue)),
      (
        "ints",
        .array([
          .int(Int64.min),
          .int(0),
          .int(Int64.max),
        ])
      ),
      (
        "floats",
        .array([
          .number(1.5),
          .number(-0.25),
          .number(1.00000000001),
          .number(.nan),
          .number(.infinity),
          .number(-.infinity),
        ])
      ),
      ("bools", .array([.bool(true), .bool(false), .null])),
      (
        "nested",
        .array([
          .array([]),
          .object([]),
          .object([
            ("k1", .int(1)),
            ("k2", .array([.object([("x", .bool(false)), ("x", .bool(true))])])),
            ("k1", .string("winner")),
          ]),
        ])
      ),
      ("dup", .object([("b", .int(2)), ("a", .int(1)), ("b", .int(3))])),
    ])

    let expected =
      #"{"dup":{"b":3,"a":1},"emptyArr":[],"emptyObj":{},"escaped\"key\\1":"quote\"slash\\nl\ncr\rtab\tbs\bff\fnul\u0000us\u001futf8:लंगर","ints":[-9223372036854775808,0,9223372036854775807],"floats":[1.5,-0.25,1.00000000001,null,null,null],"bools":[true,false,null],"nested":[[],{},{"k1":"winner","k2":[{"x":true}]}]}"#

    let formatted = complex.format()
    XCTAssertEqual(formatted, expected)

    let deduped = complex.deduplicatingObjectKeys()
    XCTAssertEqual(deduped.format(), expected)

    // Verify structural deduplication (last-wins, first-seen key order) at every level.
    guard case .object(let topPairs) = deduped else {
      XCTFail("Expected top-level .object")
      return
    }
    XCTAssertEqual(topPairs.map { $0.0 }, [
      "dup", "emptyArr", "emptyObj", escapedKey, "ints", "floats", "bools", "nested",
    ])
    guard case .object(let dupPairs) = topPairs[0].1 else {
      XCTFail("Expected deduplicated .object for 'dup'")
      return
    }
    XCTAssertEqual(dupPairs.map { $0.0 }, ["b", "a"])
    XCTAssertEqual(dupPairs[0].1.format(), "3")
    XCTAssertEqual(dupPairs[1].1.format(), "1")

    guard case .array(let nestedItems) = topPairs[7].1,
      nestedItems.count == 3,
      case .object(let innerPairs) = nestedItems[2]
    else {
      XCTFail("Expected deduplicated nested object inside 'nested'")
      return
    }
    XCTAssertEqual(innerPairs.map { $0.0 }, ["k1", "k2"])
    XCTAssertEqual(innerPairs[0].1.format(), "\"winner\"")
    guard case .array(let k2Items) = innerPairs[1].1,
      k2Items.count == 1,
      case .object(let leafObjPairs) = k2Items[0]
    else {
      XCTFail("Expected deduplicated leaf object inside 'k2'")
      return
    }
    XCTAssertEqual(leafObjPairs.map { $0.0 }, ["x"])
    XCTAssertEqual(leafObjPairs[0].1.format(), "true")

    // Verify RFC 8259 validity via JSONSerialization.
    let parsed = try XCTUnwrap(
      JSONSerialization.jsonObject(with: Data(formatted.utf8)) as? [String: Any]
    )
    XCTAssertEqual(parsed[escapedKey] as? String, escapedValue)
    let parsedDup = try XCTUnwrap(parsed["dup"] as? [String: Int])
    XCTAssertEqual(parsedDup, ["a": 1, "b": 3])
    let parsedBools = try XCTUnwrap(parsed["bools"] as? [Any])
    XCTAssertEqual(parsedBools.count, 3)
    XCTAssertEqual(parsedBools[0] as? Bool, true)
    XCTAssertEqual(parsedBools[1] as? Bool, false)
    XCTAssertTrue(parsedBools[2] is NSNull)
    let parsedFloats = try XCTUnwrap(parsed["floats"] as? [Any])
    XCTAssertEqual(parsedFloats.count, 6)
    XCTAssertTrue(parsedFloats[3] is NSNull)
    XCTAssertTrue(parsedFloats[4] is NSNull)
    XCTAssertTrue(parsedFloats[5] is NSNull)

    // Standalone scalar and empty container formatting + deduplication.
    XCTAssertEqual(JSON.null.format(), "null")
    XCTAssertEqual(JSON.bool(true).format(), "true")
    XCTAssertEqual(JSON.bool(false).format(), "false")
    XCTAssertEqual(JSON.int(Int64.min).format(), "-9223372036854775808")
    XCTAssertEqual(JSON.int(Int64.max).format(), "9223372036854775807")
    XCTAssertEqual(JSON.array([]).format(), "[]")
    XCTAssertEqual(JSON.object([]).format(), "{}")
    XCTAssertEqual(JSON.null.deduplicatingObjectKeys().format(), "null")
    XCTAssertEqual(JSON.array([]).deduplicatingObjectKeys().format(), "[]")
    XCTAssertEqual(JSON.object([]).deduplicatingObjectKeys().format(), "{}")
  }
}
