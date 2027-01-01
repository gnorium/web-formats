import Foundation
import JSONFormat
import JSONLDFormat
import WAMFormat
import XCTest

final class JSONLDAndWAMValidationTests: XCTestCase {
  // MARK: - JSONLDValue null serialization

  func testJSONLDValueNilLiteralSerializesAsNull() throws {
    let nilValue: JSONLDValue = nil
    XCTAssertNil(nilValue.value)

    let fromNilLiteral = JSON(nilValue)
    if case .null = fromNilLiteral {
      // expected
    } else {
      XCTFail("Expected JSON.null for nil JSONLDValue, got \(fromNilLiteral.format())")
    }
    XCTAssertEqual(fromNilLiteral.format(), "null")
    XCTAssertEqual(JSON(JSONLDValue(nilLiteral: ())).format(), "null")

    let ld: JSONLD = [
      .context: "https://schema.org",
      .type: JSON(JSONLDValue(.webSite)),
      .description: JSON(nilValue),
    ]
    XCTAssertEqual(ld[.description]?.format(), "null")

    let serialized = ld.format()
    XCTAssertEqual(
      serialized,
      "{\"@context\":\"https://schema.org\",\"@type\":\"WebSite\",\"description\":null}"
    )

    let parsed = try XCTUnwrap(
      JSONSerialization.jsonObject(with: Data(serialized.utf8)) as? [String: Any]
    )
    XCTAssertEqual(parsed["@context"] as? String, "https://schema.org")
    XCTAssertEqual(parsed["@type"] as? String, "WebSite")
    XCTAssertTrue(parsed["description"] is NSNull)
  }

  func testJSONLDValueTypedValueAndNestedJSONLD() throws {
    let orgType = JSONLDValue(.organization)
    XCTAssertEqual(orgType.value, "Organization")

    let orgJSON = JSON(orgType)
    if case .string(let raw) = orgJSON {
      XCTAssertEqual(raw, "Organization")
    } else {
      XCTFail("Expected JSON.string for typed JSONLDValue, got \(orgJSON.format())")
    }
    XCTAssertEqual(orgJSON.format(), "\"Organization\"")

    let nilValue: JSONLDValue = nil
    let author: JSONLD = [
      .type: JSON(JSONLDValue(.person)),
      .name: "Ada",
      .email: JSON(nilValue),
    ]
    let article: JSONLD = [
      .context: "https://schema.org",
      .type: JSON(JSONLDValue(.article)),
      .headline: "Notes",
      .author: JSON(author),
      .description: JSON(nilValue),
    ]

    XCTAssertEqual(article.context, "https://schema.org")
    XCTAssertEqual(article.type, "Article")

    let serialized = article.format()
    XCTAssertEqual(
      serialized,
      "{\"@context\":\"https://schema.org\",\"@type\":\"Article\",\"headline\":\"Notes\",\"author\":{\"@type\":\"Person\",\"name\":\"Ada\",\"email\":null},\"description\":null}"
    )

    let parsed = try XCTUnwrap(
      JSONSerialization.jsonObject(with: Data(serialized.utf8)) as? [String: Any]
    )
    XCTAssertTrue(parsed["description"] is NSNull)
    let parsedAuthor = try XCTUnwrap(parsed["author"] as? [String: Any])
    XCTAssertEqual(parsedAuthor["@type"] as? String, "Person")
    XCTAssertEqual(parsedAuthor["name"] as? String, "Ada")
    XCTAssertTrue(parsedAuthor["email"] is NSNull)
  }

  func testJSONLDTypeRawRepresentableEqualityAndHashing() {
    let allCases: [(JSONLDType, String)] = [
      (.webSite, "WebSite"),
      (.searchAction, "SearchAction"),
      (.entryPoint, "EntryPoint"),
      (.propertyValueSpecification, "PropertyValueSpecification"),
      (.organization, "Organization"),
      (.person, "Person"),
      (.article, "Article"),
      (.blogPosting, "BlogPosting"),
      (.breadcrumbList, "BreadcrumbList"),
      (.listItem, "ListItem"),
      (.imageObject, "ImageObject"),
      (.videoObject, "VideoObject"),
      (.webPage, "WebPage"),
      (.aboutPage, "AboutPage"),
      (.contactPage, "ContactPage"),
      (.faqPage, "FAQPage"),
      (.profilePage, "ProfilePage"),
      (.searchResultsPage, "SearchResultsPage"),
    ]

    var uniqueSet: Set<JSONLDType> = []
    for (type, expectedRaw) in allCases {
      XCTAssertEqual(type.rawValue, expectedRaw)
      XCTAssertEqual(JSONLDType(rawValue: expectedRaw), type)
      XCTAssertTrue(type == JSONLDType(rawValue: expectedRaw))
      uniqueSet.insert(type)
    }
    XCTAssertEqual(uniqueSet.count, allCases.count)
    XCTAssertNotEqual(JSONLDType.webSite, JSONLDType.webPage)

    for invalid in ["", "website", "WebSite ", "UnknownType", "ARTICLE"] {
      XCTAssertNil(JSONLDType(rawValue: invalid))
    }
  }

  // MARK: - WAM(dict:) per-entry array validation

  func testWAMInitDictPreservesValidIconsAndScreenshotsDespiteMalformedEntries() throws {
    let iconsInput: [Any] = [
      ["src": "/icon-192.png", "sizes": "192x192", "type": "image/png", "purpose": "any"],
      "not-a-dictionary",
      42,
      NSNull(),
      ["sizes": "512x512"],
      ["src": 123] as [String: Any],
      ["src": "/icon-512.png", "sizes": 512, "type": "image/png"] as [String: Any],
    ]
    let screenshotsInput: [Any] = [
      99,
      ["src": "/shot-1.png", "sizes": "1280x720", "type": "image/webp"],
      ["type": "image/png"],
      "malformed",
      ["src": "/shot-2.png"],
    ]

    let wam = WAM(dict: [
      "icons": iconsInput,
      "screenshots": screenshotsInput,
    ])

    let icons = try XCTUnwrap(wam.icons)
    XCTAssertEqual(icons.count, 2)
    XCTAssertEqual(icons[0].src, "/icon-192.png")
    XCTAssertEqual(icons[0].sizes, "192x192")
    XCTAssertEqual(icons[0].type, "image/png")
    XCTAssertEqual(icons[0].purpose, "any")
    XCTAssertEqual(icons[1].src, "/icon-512.png")
    XCTAssertNil(icons[1].sizes)
    XCTAssertEqual(icons[1].type, "image/png")
    XCTAssertNil(icons[1].purpose)

    let screenshots = try XCTUnwrap(wam.screenshots)
    XCTAssertEqual(screenshots.count, 2)
    XCTAssertEqual(screenshots[0].src, "/shot-1.png")
    XCTAssertEqual(screenshots[0].sizes, "1280x720")
    XCTAssertEqual(screenshots[0].type, "image/webp")
    XCTAssertNil(screenshots[0].purpose)
    XCTAssertNil(screenshots[0].formFactor)
    XCTAssertNil(screenshots[0].platform)
    XCTAssertNil(screenshots[0].label)
    XCTAssertEqual(screenshots[1].src, "/shot-2.png")
    XCTAssertNil(screenshots[1].sizes)
    XCTAssertNil(screenshots[1].type)
    XCTAssertNil(screenshots[1].purpose)
    XCTAssertNil(screenshots[1].formFactor)
    XCTAssertNil(screenshots[1].platform)
    XCTAssertNil(screenshots[1].label)
  }

  func testWAMInitDictPreservesValidShortcutsAndNestedIconsDespiteMalformedEntries() throws {
    let nestedIconsInput: [Any] = [
      "bad-icon",
      ["src": "/search-96.png", "sizes": "96x96"],
      ["sizes": "48x48"],
      123,
      NSNull(),
      ["src": "/search-192.png", "type": "image/png"],
    ]
    let shortcutsInput: [Any] = [
      "not-a-shortcut",
      42,
      NSNull(),
      ["name": "Missing URL"],
      ["url": "/missing-name"],
      ["name": 7, "url": "/bad-name"] as [String: Any],
      [
        "name": "Search",
        "short_name": "Find",
        "description": "Search entries",
        "url": "/search",
        "icons": nestedIconsInput,
      ] as [String: Any],
      [
        "name": "Home",
        "short_name": 123,
        "url": "/",
        "icons": "not-an-array",
      ] as [String: Any],
    ]

    let wam = WAM(dict: ["shortcuts": shortcutsInput])

    let shortcuts = try XCTUnwrap(wam.shortcuts)
    XCTAssertEqual(shortcuts.count, 2)

    XCTAssertEqual(shortcuts[0].name, "Search")
    XCTAssertEqual(shortcuts[0].shortName, "Find")
    XCTAssertEqual(shortcuts[0].description, "Search entries")
    XCTAssertEqual(shortcuts[0].url, "/search")
    let searchIcons = try XCTUnwrap(shortcuts[0].icons)
    XCTAssertEqual(searchIcons.count, 2)
    XCTAssertEqual(searchIcons[0].src, "/search-96.png")
    XCTAssertEqual(searchIcons[0].sizes, "96x96")
    XCTAssertEqual(searchIcons[1].src, "/search-192.png")
    XCTAssertEqual(searchIcons[1].type, "image/png")

    XCTAssertEqual(shortcuts[1].name, "Home")
    XCTAssertNil(shortcuts[1].shortName)
    XCTAssertNil(shortcuts[1].description)
    XCTAssertEqual(shortcuts[1].url, "/")
    XCTAssertNil(shortcuts[1].icons)
  }

  func testWAMInitDictPreservesValidCategoriesAndRelatedApplicationsDespiteMalformedEntries() throws {
    let categoriesInput: [Any] = [
      "books",
      42,
      true,
      NSNull(),
      ["nested"],
      "reference",
      "education",
    ]
    let relatedAppsInput: [Any] = [
      ["platform": "play", "url": "https://play.google.com/store/apps/details?id=com.example"],
      "not-a-dict",
      123,
      NSNull(),
      ["platform": "bad", "id": 999] as [String: Any],
      ["platform": "itunes", "id": "123456789"],
    ]

    let wam = WAM(dict: [
      "categories": categoriesInput,
      "related_applications": relatedAppsInput,
    ])

    XCTAssertEqual(wam.categories, ["books", "reference", "education"])

    let relatedApps = try XCTUnwrap(wam.relatedApplications)
    XCTAssertEqual(relatedApps.count, 2)
    let expectedPlayApp = try XCTUnwrap(
      WAM.RelatedApplication(
        platform: "play",
        url: "https://play.google.com/store/apps/details?id=com.example"
      )
    )
    let expectedITunesApp = try XCTUnwrap(
      WAM.RelatedApplication(platform: "itunes", id: "123456789")
    )
    XCTAssertEqual(relatedApps[0], expectedPlayApp)
    XCTAssertEqual(relatedApps[1], expectedITunesApp)
  }

  func testWAMInitDictFromJSONSerializationAndNonArrayFields() throws {
    let rawJSON = """
      {
        "name": "Gnorium",
        "categories": ["books", 123, null, "reference"],
        "icons": [{"src": "/a.png", "sizes": "64x64"}, "bad", {"sizes": "32x32"}, {"src": "/b.png"}],
        "screenshots": [null, {"src": "/s.png"}],
        "shortcuts": [
          "invalid",
          {"name": "Lookup", "url": "/lookup", "icons": [42, {"src": "/l.png"}]}
        ],
        "related_applications": [
          {"platform": "play", "id": "org.gnorium"},
          {"platform": "web", "id": 5},
          "bad"
        ]
      }
      """
    let decoded = try XCTUnwrap(
      JSONSerialization.jsonObject(with: Data(rawJSON.utf8)) as? [String: Any]
    )
    let wam = WAM(dict: decoded)

    XCTAssertEqual(wam.name, "Gnorium")
    XCTAssertEqual(wam.categories, ["books", "reference"])
    XCTAssertEqual(wam.icons?.map { $0.src }, ["/a.png", "/b.png"])
    XCTAssertEqual(wam.screenshots?.map { $0.src }, ["/s.png"])
    XCTAssertEqual(wam.shortcuts?.count, 1)
    XCTAssertEqual(wam.shortcuts?[0].name, "Lookup")
    XCTAssertEqual(wam.shortcuts?[0].icons?.map { $0.src }, ["/l.png"])
    let expectedGnoriumApp = try XCTUnwrap(
      WAM.RelatedApplication(platform: "play", id: "org.gnorium")
    )
    XCTAssertEqual(wam.relatedApplications, [expectedGnoriumApp])

    // Non-array values stay nil.
    let nonArrayWAM = WAM(dict: [
      "icons": "not-an-array",
      "screenshots": 123,
      "shortcuts": ["name": "single-dict"],
      "categories": "books",
      "related_applications": true,
    ])
    XCTAssertNil(nonArrayWAM.icons)
    XCTAssertNil(nonArrayWAM.screenshots)
    XCTAssertNil(nonArrayWAM.shortcuts)
    XCTAssertNil(nonArrayWAM.categories)
    XCTAssertNil(nonArrayWAM.relatedApplications)
  }
}
