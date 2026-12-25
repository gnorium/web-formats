import JSONFormat
import EmbeddedSwiftUtilities

/// Type-safe dictionary for schema.org structured data
@dynamicMemberLookup
public struct JSONLD: ExpressibleByDictionaryLiteral, JSONLDFormattable, @unchecked Sendable {
  internal var properties: JSON

  public var context: String? {
    if case .string(let str) = self[.context] { return str }
    return nil
  }

  public var type: String? {
    if case .string(let str) = self[.type] { return str }
    return nil
  }

  public init(properties: JSON) {
    self.properties = properties.deduplicatingObjectKeys()
  }

  public init(dictionaryLiteral elements: (JSONLDKey, JSON)...) {
    self.properties = JSON.object(elements.map { ($0.0.rawValue, $0.1) }).deduplicatingObjectKeys()
  }

  public subscript(key: JSONLDKey) -> JSON? {
    self[dynamicMember: key.rawValue]
  }

  public subscript(dynamicMember key: String) -> JSON? {
    if case .object(let pairs) = properties {
      var matched: JSON?
      for (k, v) in pairs {
        if stringEquals(k, key) { matched = v }
      }
      return matched
    }
    return nil
  }

  public func format() -> String {
    scriptSafeJSON(properties.format())
  }
}

// Convert JSONLD types to JSON
extension JSON {
  public init(_ value: JSONLDType) { self = .string(value.rawValue) }
  public init(_ value: JSONLDValue) {
    if let str = value.value {
      self = .string(str)
    } else {
      self = .null
    }
  }
  public init(_ value: JSONLD) { self = value.properties }
}
