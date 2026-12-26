#if SERVER
  import Foundation
  #if canImport(Darwin)
    import CoreFoundation
  #endif
  import JSONFormat
  import WebTypes

  public struct WAM: WAMFormattable {
    public struct Fingerprint: Sendable, Equatable, Hashable, JSONFormattable {
      public let type: String
      public let value: String

      public init(type: String, value: String) {
        self.type = type
        self.value = value
      }

      public init?(dict: [String: Any]) {
        guard let type = WAM.nonBlankString(dict["type"]),
          let value = WAM.nonBlankString(dict["value"])
        else { return nil }
        self.type = type
        self.value = value
      }

      public func format() -> String {
        toJSONObject().format()
      }

      public func toJSONObject() -> JSONObject {
        JSONObject([
          ("type", .string(type)),
          ("value", .string(value)),
        ])
      }
    }

    public struct RelatedApplication: Sendable, Equatable, Hashable, JSONFormattable {
      public let platform: String
      public let url: String?
      public let id: String?
      public let minVersion: String?
      public let fingerprints: [Fingerprint]?

      public init(
        platform: String,
        url: String? = nil,
        id: String? = nil,
        minVersion: String? = nil,
        fingerprints: [Fingerprint]? = nil
      ) {
        self.platform = platform
        self.url = url
        self.id = id
        self.minVersion = minVersion
        self.fingerprints = fingerprints
      }

      public init?(dict: [String: Any]) {
        guard let platform = WAM.nonBlankString(dict["platform"]) else { return nil }
        let url = WAM.nonBlankString(dict["url"])
        let id = WAM.nonBlankString(dict["id"])
        guard url != nil || id != nil else { return nil }
        let minVersion = WAM.nonBlankString(dict["min_version"])
        let fingerprints = WAM.parseFingerprints(dict["fingerprints"])
        self.platform = platform
        self.url = url
        self.id = id
        self.minVersion = minVersion
        self.fingerprints = fingerprints
      }

      public func format() -> String {
        toJSONObject().format()
      }

      public func toJSONObject() -> JSONObject {
        var pairs: [(String, JSON)] = [("platform", .string(platform))]
        if let url = url { pairs.append(("url", .string(url))) }
        if let id = id { pairs.append(("id", .string(id))) }
        if let minVersion = minVersion { pairs.append(("min_version", .string(minVersion))) }
        if let fingerprints = fingerprints {
          pairs.append(
            ("fingerprints", .array(fingerprints.map { .object($0.toJSONObject().pairs) })))
        }
        return JSONObject(pairs)
      }
    }

    public var backgroundColor: String?
    public var categories: [String]?
    public var description: String?
    public var dir: WAMTextDirection?
    public var display: WAMDisplayMode?
    public var icons: [ImageResource]?
    public var iarc_rating_id: String?
    public var id: String?
    public var lang: String?
    public var name: String?
    public var orientation: OrientationLockType?
    public var preferRelatedApplications: Bool?
    public var relatedApplications: [RelatedApplication]?
    public var scope: String?
    public var screenshots: [ScreenshotResource]?
    public var shortName: String?
    public var shortcuts: [WAMShortcutItem]?
    public var startUrl: String?
    public var themeColor: String?

    public init(
      backgroundColor: String? = nil,
      categories: [String]? = nil,
      description: String? = nil,
      dir: WAMTextDirection? = nil,
      display: WAMDisplayMode? = nil,
      icons: [ImageResource]? = nil,
      iarc_rating_id: String? = nil,
      id: String? = nil,
      lang: String? = nil,
      name: String? = nil,
      orientation: OrientationLockType? = nil,
      preferRelatedApplications: Bool? = nil,
      relatedApplications: [RelatedApplication]? = nil,
      scope: String? = nil,
      screenshots: [ScreenshotResource]? = nil,
      shortName: String? = nil,
      shortcuts: [WAMShortcutItem]? = nil,
      startUrl: String? = nil,
      themeColor: String? = nil
    ) {
      self.backgroundColor = backgroundColor
      self.categories = categories
      self.description = description
      self.dir = dir
      self.display = display
      self.icons = icons
      self.iarc_rating_id = iarc_rating_id
      self.id = id
      self.lang = lang
      self.name = name
      self.orientation = orientation
      self.preferRelatedApplications = preferRelatedApplications
      self.relatedApplications = relatedApplications
      self.scope = scope
      self.screenshots = screenshots
      self.shortName = shortName
      self.shortcuts = shortcuts
      self.startUrl = startUrl
      self.themeColor = themeColor
    }

    private static func isASCIIWhitespace(_ byte: UInt8) -> Bool {
      byte == 0x09 || byte == 0x0A || byte == 0x0C || byte == 0x0D || byte == 0x20
    }

    private static func trimASCIIWhitespace(_ raw: String) -> String {
      let bytes = Array(raw.utf8)
      var start = 0
      while start < bytes.count && isASCIIWhitespace(bytes[start]) {
        start += 1
      }
      var end = bytes.count
      while end > start && isASCIIWhitespace(bytes[end - 1]) {
        end -= 1
      }
      if start == end { return "" }
      if start == 0 && end == bytes.count { return raw }
      return String(decoding: bytes[start..<end], as: UTF8.self)
    }

    private static func normalizeASCIIEnumToken(_ raw: String) -> String {
      let bytes = Array(raw.utf8)
      var start = 0
      while start < bytes.count && isASCIIWhitespace(bytes[start]) {
        start += 1
      }
      var end = bytes.count
      while end > start && isASCIIWhitespace(bytes[end - 1]) {
        end -= 1
      }
      if start == end { return "" }
      var normalized: [UInt8] = []
      normalized.reserveCapacity(end - start)
      for index in start..<end {
        let byte = bytes[index]
        normalized.append((byte >= 0x41 && byte <= 0x5A) ? (byte + 32) : byte)
      }
      return String(decoding: normalized, as: UTF8.self)
    }

    private static func nonBlankString(_ raw: Any?) -> String? {
      guard let string = raw as? String else { return nil }
      guard !trimASCIIWhitespace(string).utf8.isEmpty else { return nil }
      return string
    }

    private static func parseStrictBool(_ raw: Any?) -> Bool? {
      guard let raw else { return nil }
      let runtimeType = type(of: raw)
      if runtimeType == Bool.self {
        return raw as? Bool
      }
      if runtimeType == Int.self || runtimeType == Int64.self || runtimeType == Int32.self
        || runtimeType == Int16.self || runtimeType == Int8.self
        || runtimeType == UInt.self || runtimeType == UInt64.self || runtimeType == UInt32.self
        || runtimeType == UInt16.self || runtimeType == UInt8.self
        || runtimeType == Double.self || runtimeType == Float.self
      {
        return nil
      }
      if let number = raw as? NSNumber {
        #if canImport(Darwin)
          if CFGetTypeID(number) == CFBooleanGetTypeID() {
            return number.boolValue
          }
          return nil
        #else
          if String(cString: number.objCType) == "B" {
            return number.boolValue
          }
          return nil
        #endif
      }
      return nil
    }

    private static func parseFingerprints(_ raw: Any?) -> [Fingerprint]? {
      guard let rawArray = raw as? [Any] else { return nil }
      let parsed = rawArray.compactMap { entry -> Fingerprint? in
        guard let fpDict = entry as? [String: Any] else { return nil }
        return Fingerprint(dict: fpDict)
      }
      return parsed.isEmpty ? nil : parsed
    }

    private static func parseRelatedApplications(_ raw: Any?) -> [RelatedApplication]? {
      guard let rawArray = raw as? [Any] else { return nil }
      return rawArray.compactMap { entry -> RelatedApplication? in
        guard let appDict = entry as? [String: Any] else { return nil }
        return RelatedApplication(dict: appDict)
      }
    }

    private static func parseImageResources(_ raw: Any?) -> [ImageResource]? {
      guard let rawArray = raw as? [Any] else { return nil }
      return rawArray.compactMap { entry in
        guard let iconDict = entry as? [String: Any],
          let src = iconDict["src"] as? String
        else { return nil }
        return ImageResource(
          src: src,
          sizes: iconDict["sizes"] as? String,
          type: iconDict["type"] as? String,
          purpose: iconDict["purpose"] as? String
        )
      }
    }

    private static func parseScreenshotResources(_ raw: Any?) -> [ScreenshotResource]? {
      guard let rawArray = raw as? [Any] else { return nil }
      return rawArray.compactMap { entry in
        guard let shotDict = entry as? [String: Any],
          let src = shotDict["src"] as? String
        else { return nil }
        return ScreenshotResource(
          src: src,
          sizes: shotDict["sizes"] as? String,
          type: shotDict["type"] as? String,
          purpose: shotDict["purpose"] as? String,
          formFactor: shotDict["form_factor"] as? String,
          platform: shotDict["platform"] as? String,
          label: shotDict["label"] as? String
        )
      }
    }

    public init(dict: [String: Any]) {
      self.backgroundColor = dict["background_color"] as? String
      if let categoriesArray = dict["categories"] as? [Any] {
        self.categories = categoriesArray.compactMap { $0 as? String }
      }
      self.description = dict["description"] as? String
      if let dirStr = dict["dir"] as? String {
        self.dir = WAMTextDirection(rawValue: Self.normalizeASCIIEnumToken(dirStr))
      }
      if let displayStr = dict["display"] as? String {
        self.display = WAMDisplayMode(rawValue: Self.normalizeASCIIEnumToken(displayStr))
      }
      self.icons = Self.parseImageResources(dict["icons"])
      self.iarc_rating_id = dict["iarc_rating_id"] as? String
      self.id = dict["id"] as? String
      self.lang = dict["lang"] as? String
      self.name = dict["name"] as? String
      if let orientationStr = dict["orientation"] as? String {
        self.orientation = OrientationLockType(
          rawValue: Self.normalizeASCIIEnumToken(orientationStr))
      }
      self.preferRelatedApplications = Self.parseStrictBool(dict["prefer_related_applications"])
      self.relatedApplications = Self.parseRelatedApplications(dict["related_applications"])
      self.scope = dict["scope"] as? String
      self.screenshots = Self.parseScreenshotResources(dict["screenshots"])
      self.shortName = dict["short_name"] as? String
      if let shortcutsArray = dict["shortcuts"] as? [Any] {
        self.shortcuts = shortcutsArray.compactMap { entry in
          guard let shortcutDict = entry as? [String: Any],
            let name = shortcutDict["name"] as? String,
            let url = shortcutDict["url"] as? String
          else { return nil }
          return WAMShortcutItem(
            name: name,
            shortName: shortcutDict["short_name"] as? String,
            description: shortcutDict["description"] as? String,
            url: url,
            icons: Self.parseImageResources(shortcutDict["icons"])
          )
        }
      }
      self.startUrl = dict["start_url"] as? String
      self.themeColor = dict["theme_color"] as? String
    }

    public func format() -> String {
      return toJSONObject().format()
    }

    public func toJSONObject() -> JSONObject {
      var pairs: [(String, JSON)] = []

      if let backgroundColor = backgroundColor {
        pairs.append(("background_color", .string(backgroundColor)))
      }
      if let categories = categories { pairs.append(("categories", .array(categories.map { .string($0) }))) }
      if let description = description { pairs.append(("description", .string(description))) }
      if let dir = dir { pairs.append(("dir", .string(dir.rawValue))) }
      if let display = display { pairs.append(("display", .string(display.rawValue))) }
      if let icons = icons {
        let iconsJSON = icons.map { icon -> JSON in
          var iconPairs: [(String, JSON)] = [("src", .string(icon.src))]
          if let sizes = icon.sizes { iconPairs.append(("sizes", .string(sizes))) }
          if let type = icon.type { iconPairs.append(("type", .string(type))) }
          if let purpose = icon.purpose { iconPairs.append(("purpose", .string(purpose))) }
          return .object(iconPairs)
        }
        pairs.append(("icons", .array(iconsJSON)))
      }
      if let iarc_rating_id = iarc_rating_id { pairs.append(("iarc_rating_id", .string(iarc_rating_id))) }
      if let id = id { pairs.append(("id", .string(id))) }
      if let lang = lang { pairs.append(("lang", .string(lang))) }
      if let name = name { pairs.append(("name", .string(name))) }
      if let orientation = orientation { pairs.append(("orientation", .string(orientation.rawValue))) }
      if let preferRelatedApplications = preferRelatedApplications {
        pairs.append(("prefer_related_applications", .bool(preferRelatedApplications)))
      }
      if let relatedApplications = relatedApplications {
        pairs.append(
          ("related_applications", .array(relatedApplications.map { .object($0.toJSONObject().pairs) })))
      }
      if let scope = scope { pairs.append(("scope", .string(scope))) }
      if let screenshots = screenshots {
        let screenshotsJSON = screenshots.map { screenshot -> JSON in
          var shotPairs: [(String, JSON)] = [("src", .string(screenshot.src))]
          if let sizes = screenshot.sizes { shotPairs.append(("sizes", .string(sizes))) }
          if let type = screenshot.type { shotPairs.append(("type", .string(type))) }
          if let purpose = screenshot.purpose { shotPairs.append(("purpose", .string(purpose))) }
          if let formFactor = screenshot.formFactor {
            shotPairs.append(("form_factor", .string(formFactor)))
          }
          if let platform = screenshot.platform {
            shotPairs.append(("platform", .string(platform)))
          }
          if let label = screenshot.label { shotPairs.append(("label", .string(label))) }
          return .object(shotPairs)
        }
        pairs.append(("screenshots", .array(screenshotsJSON)))
      }
      if let shortName = shortName { pairs.append(("short_name", .string(shortName))) }
      if let shortcuts = shortcuts {
        pairs.append(("shortcuts", .array(shortcuts.map { .object($0.toJSONObject().pairs) })))
      }
      if let startUrl = startUrl { pairs.append(("start_url", .string(startUrl))) }
      if let themeColor = themeColor { pairs.append(("theme_color", .string(themeColor))) }

      return JSONObject(pairs)
    }
  }
#endif
