import Foundation
import WAMFormat
import XCTest

final class Wave50WAMScreenshotRoundTripTests: XCTestCase {

  // MARK: - F31: WAM screenshot metadata round-trip

  func testWAMScreenshotDictRoundTripPreservesDeviceAndAccessibilityMetadata() throws {
    let rawJSON = """
      {
        "name": "Gnorium",
        "screenshots": [
          {
            "src": "/desktop.png",
            "sizes": "1280x720",
            "type": "image/png",
            "purpose": "any",
            "form_factor": "wide",
            "platform": "windows",
            "label": "Dictionary search results"
          },
          {
            "src": "/mobile.webp",
            "sizes": "390x844",
            "type": "image/webp",
            "form_factor": "narrow",
            "platform": "ios",
            "label": "Lexico entry reader"
          }
        ]
      }
      """

    let parsedDict = try XCTUnwrap(
      JSONSerialization.jsonObject(with: Data(rawJSON.utf8)) as? [String: Any]
    )
    let firstPass = WAM(dict: parsedDict)
    let firstShots = try XCTUnwrap(firstPass.screenshots)
    XCTAssertEqual(firstShots.count, 2)

    XCTAssertEqual(firstShots[0].src, "/desktop.png")
    XCTAssertEqual(firstShots[0].sizes, "1280x720")
    XCTAssertEqual(firstShots[0].type, "image/png")
    XCTAssertEqual(firstShots[0].purpose, "any")
    XCTAssertEqual(firstShots[0].formFactor, "wide")
    XCTAssertEqual(firstShots[0].platform, "windows")
    XCTAssertEqual(firstShots[0].label, "Dictionary search results")

    XCTAssertEqual(firstShots[1].src, "/mobile.webp")
    XCTAssertEqual(firstShots[1].sizes, "390x844")
    XCTAssertEqual(firstShots[1].type, "image/webp")
    XCTAssertNil(firstShots[1].purpose)
    XCTAssertEqual(firstShots[1].formFactor, "narrow")
    XCTAssertEqual(firstShots[1].platform, "ios")
    XCTAssertEqual(firstShots[1].label, "Lexico entry reader")

    // Serialize back to JSON and re-parse to prove full round-trip symmetry.
    let serialized = firstPass.format()
    let reparsedDict = try XCTUnwrap(
      JSONSerialization.jsonObject(with: Data(serialized.utf8)) as? [String: Any]
    )
    let rawShots = try XCTUnwrap(reparsedDict["screenshots"] as? [[String: Any]])
    XCTAssertEqual(rawShots.count, 2)
    XCTAssertEqual(rawShots[0]["src"] as? String, "/desktop.png")
    XCTAssertEqual(rawShots[0]["sizes"] as? String, "1280x720")
    XCTAssertEqual(rawShots[0]["type"] as? String, "image/png")
    XCTAssertEqual(rawShots[0]["purpose"] as? String, "any")
    XCTAssertEqual(rawShots[0]["form_factor"] as? String, "wide")
    XCTAssertEqual(rawShots[0]["platform"] as? String, "windows")
    XCTAssertEqual(rawShots[0]["label"] as? String, "Dictionary search results")

    XCTAssertEqual(rawShots[1]["src"] as? String, "/mobile.webp")
    XCTAssertNil(rawShots[1]["purpose"])
    XCTAssertEqual(rawShots[1]["form_factor"] as? String, "narrow")
    XCTAssertEqual(rawShots[1]["platform"] as? String, "ios")
    XCTAssertEqual(rawShots[1]["label"] as? String, "Lexico entry reader")

    let secondPass = WAM(dict: reparsedDict)
    XCTAssertEqual(secondPass.screenshots, firstPass.screenshots)
  }

  func testWAMProgrammaticScreenshotInitSerializesOptionalMetadataOnlyWhenSet() throws {
    let manifest = WAM(
      name: "Gnorium",
      screenshots: [
        .init(
          src: "/desktop.png",
          formFactor: "wide",
          platform: "windows",
          label: "Dictionary search results"
        ),
        .init(src: "/plain.png"),
      ]
    )

    let serialized = manifest.format()
    let dict = try XCTUnwrap(
      JSONSerialization.jsonObject(with: Data(serialized.utf8)) as? [String: Any]
    )
    let shots = try XCTUnwrap(dict["screenshots"] as? [[String: Any]])
    XCTAssertEqual(shots.count, 2)
    XCTAssertEqual(shots[0]["src"] as? String, "/desktop.png")
    XCTAssertEqual(shots[0]["form_factor"] as? String, "wide")
    XCTAssertEqual(shots[0]["platform"] as? String, "windows")
    XCTAssertEqual(shots[0]["label"] as? String, "Dictionary search results")
    XCTAssertNil(shots[0]["sizes"])
    XCTAssertNil(shots[0]["type"])
    XCTAssertNil(shots[0]["purpose"])

    XCTAssertEqual(shots[1].count, 1)
    XCTAssertEqual(shots[1]["src"] as? String, "/plain.png")
  }

  func testWAMScreenshotIgnoresNonStringMetadataFieldsWithoutDroppingEntry() throws {
    let wam = WAM(dict: [
      "screenshots": [
        [
          "src": "/mixed.png",
          "form_factor": 123,
          "platform": true,
          "label": ["not", "a", "string"],
        ] as [String: Any]
      ]
    ])

    let shots = try XCTUnwrap(wam.screenshots)
    XCTAssertEqual(shots.count, 1)
    XCTAssertEqual(shots[0].src, "/mixed.png")
    XCTAssertNil(shots[0].formFactor)
    XCTAssertNil(shots[0].platform)
    XCTAssertNil(shots[0].label)
  }
}
