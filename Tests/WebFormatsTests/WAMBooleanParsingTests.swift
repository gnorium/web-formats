#if canImport(CoreFoundation)
  import CoreFoundation
#endif
import Foundation
import WAMFormat
import XCTest

final class WAMBooleanParsingTests: XCTestCase {
  func testPreferRelatedApplicationsAcceptsSwiftAndFoundationBooleans() throws {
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

    #if canImport(CoreFoundation)
      let cfTrue: Any = kCFBooleanTrue!
      let cfFalse: Any = kCFBooleanFalse!
      XCTAssertEqual(WAM(dict: ["prefer_related_applications": cfTrue]).preferRelatedApplications, true)
      XCTAssertEqual(WAM(dict: ["prefer_related_applications": cfFalse]).preferRelatedApplications, false)
    #endif

    let trueDict = try XCTUnwrap(
      JSONSerialization.jsonObject(
        with: Data(#"{"prefer_related_applications":true}"#.utf8)
      ) as? [String: Any]
    )
    XCTAssertEqual(WAM(dict: trueDict).preferRelatedApplications, true)

    let falseDict = try XCTUnwrap(
      JSONSerialization.jsonObject(
        with: Data(#"{"prefer_related_applications":false}"#.utf8)
      ) as? [String: Any]
    )
    XCTAssertEqual(WAM(dict: falseDict).preferRelatedApplications, false)
  }

  func testPreferRelatedApplicationsRejectsNumericAndStringValuesIncludingCharNSNumbers() throws {
    let invalidValues: [Any] = [
      0,
      1,
      Int8(0),
      Int8(1),
      CChar(0),
      CChar(1),
      UInt8(1),
      1.0,
      0.0,
      NSNumber(value: 0),
      NSNumber(value: 1),
      NSNumber(value: Int8(0)),
      NSNumber(value: Int8(1)),
      NSNumber(value: UInt8(0)),
      NSNumber(value: UInt8(1)),
      NSNumber(value: Int64(1)),
      NSNumber(value: CChar(1)),
      NSNumber(value: 1.0),
      NSNumber(value: 0.0),
      "true",
      "false",
      NSNull(),
    ]

    for invalid in invalidValues {
      XCTAssertNil(
        WAM(dict: ["prefer_related_applications": invalid]).preferRelatedApplications,
        "Expected numeric/non-Boolean value \(invalid) (\(type(of: invalid))) to be rejected"
      )
    }

    for numericJSON in [#"{"prefer_related_applications":1}"#, #"{"prefer_related_applications":0}"#] {
      let dict = try XCTUnwrap(
        JSONSerialization.jsonObject(with: Data(numericJSON.utf8)) as? [String: Any]
      )
      XCTAssertNil(WAM(dict: dict).preferRelatedApplications)
    }
  }
}
