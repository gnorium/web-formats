import EmbeddedSwiftUtilities

public enum JSON: JSONFormattable, @unchecked Sendable {
  case string(String)
  case int(Int64)
  case number(Double)
  case bool(Bool)
  case null
  case array([JSON])
  case object([(String, JSON)])

  public func format() -> String {
    switch self {
    case .string(let str):
      return "\"\(jsonEscapeString(str))\""
    case .int(let num):
      return int64ToString(num)
    case .number(let num):
      return formatJSONNumber(num)
    case .bool(let b):
      return b ? "true" : "false"
    case .null:
      return "null"
    case .array(let arr):
      let items = stringJoin(arr.map { $0.format() }, separator: ",")
      return "[\(items)]"
    case .object(let pairs):
      let uniquePairs = deduplicateJSONPairs(pairs)
      let renderedPairs = stringJoin(
        uniquePairs.map { "\"\(jsonEscapeString($0.0))\":\($0.1.format())" }, separator: ",")
      return "{\(renderedPairs)}"
    }
  }

  /// Returns a copy with duplicate object keys resolved using last-wins
  /// semantics (preserving first-seen key order) across nested objects and
  /// arrays so lookup and serialization observe the same representation.
  public func deduplicatingObjectKeys() -> JSON {
    switch self {
    case .object(let pairs):
      let uniquePairs = deduplicateJSONPairs(pairs)
      return .object(uniquePairs.map { ($0.0, $0.1.deduplicatingObjectKeys()) })
    case .array(let items):
      return .array(items.map { $0.deduplicatingObjectKeys() })
    default:
      return self
    }
  }
}

/// Deduplicates object key-value pairs using last-wins semantics while
/// preserving first-seen key order. Uses byte-level `FastString` keys so it is
/// safe in Embedded Swift (WASM).
public func deduplicateJSONPairs(_ pairs: [(String, JSON)]) -> [(String, JSON)] {
  guard pairs.count > 1 else { return pairs }
  var result: [(String, JSON)] = []
  result.reserveCapacity(pairs.count)
  var indexByKey: [FastString: Int] = [:]
  indexByKey.reserveCapacity(pairs.count)
  for (key, value) in pairs {
    let fastKey = FastString(key)
    if let existingIndex = indexByKey[fastKey] {
      result[existingIndex] = (key, value)
    } else {
      indexByKey[fastKey] = result.count
      result.append((key, value))
    }
  }
  return result
}

// Convenience constructors from Swift types
extension JSON {
  public init(_ value: String) { self = .string(value) }
  public init(_ value: Int) { self = .int(Int64(value)) }
  public init(_ value: Int64) { self = .int(value) }
  public init(_ value: Double) { self = .number(value) }
  public init(_ value: Bool) { self = .bool(value) }
  public init(_ value: [JSON]) { self = .array(value) }
  public init(_ value: [(String, JSON)]) { self = .object(deduplicateJSONPairs(value)) }

  public init(_ value: [String]) {
    self = .array(value.map { .string($0) })
  }

  public init(_ value: [Int]) {
    self = .array(value.map { .int(Int64($0)) })
  }

  public init(_ value: [Int64]) {
    self = .array(value.map { .int($0) })
  }

  public init(_ value: [Double]) {
    self = .array(value.map { .number($0) })
  }

  public init(_ value: [Bool]) {
    self = .array(value.map { .bool($0) })
  }
}

extension JSON: ExpressibleByStringLiteral {
  public init(stringLiteral value: String) { self = .string(value) }
}

extension JSON: ExpressibleByFloatLiteral {
  public init(floatLiteral value: Double) { self = .number(value) }
}

extension JSON: ExpressibleByIntegerLiteral {
  public init(integerLiteral value: Int) { self = .int(Int64(value)) }
}

extension JSON: ExpressibleByBooleanLiteral {
  public init(booleanLiteral value: Bool) { self = .bool(value) }
}

extension JSON: ExpressibleByArrayLiteral {
  public init(arrayLiteral elements: JSON...) { self = .array(elements) }
}

extension JSON: ExpressibleByDictionaryLiteral {
  public init(dictionaryLiteral elements: (String, JSON)...) {
    self = .object(deduplicateJSONPairs(elements))
  }
}
