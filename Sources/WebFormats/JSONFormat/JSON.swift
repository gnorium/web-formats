import EmbeddedSwiftUtilities

public enum JSON: JSONFormattable, @unchecked Sendable {
  case string(String)
  case int(Int64)
  case number(Double)
  case bool(Bool)
  case null
  case array([JSON])
  case object([(String, JSON)])

  private enum FormatFrame {
    case array([JSON], Int)
    case object([(String, JSON)], Int)
  }

  private struct DedupFrame {
    enum Kind {
      case array
      case object
    }

    let kind: Kind
    let sourceArray: [JSON]
    let sourceObject: [(String, JSON)]
    var index: Int
    var builtArray: [JSON]
    var builtObject: [(String, JSON)]
  }

  public func format() -> String {
    var out: [UInt8] = []
    var stack: [FormatFrame] = []

    Self.appendOrPush(self, to: &out, stack: &stack)

    while !stack.isEmpty {
      let topIndex = stack.count - 1
      switch stack[topIndex] {
      case .array(let items, let index):
        if index < items.count {
          if index > 0 {
            out.append(0x2C)  // ','
          }
          let nextValue = items[index]
          stack[topIndex] = .array(items, index + 1)
          Self.appendOrPush(nextValue, to: &out, stack: &stack)
        } else {
          out.append(0x5D)  // ']'
          _ = stack.popLast()
        }
      case .object(let pairs, let index):
        if index < pairs.count {
          if index > 0 {
            out.append(0x2C)  // ','
          }
          let pair = pairs[index]
          stack[topIndex] = .object(pairs, index + 1)
          out.append(0x22)  // '"'
          out.append(contentsOf: jsonEscapeString(pair.0).utf8)
          out.append(0x22)  // '"'
          out.append(0x3A)  // ':'
          Self.appendOrPush(pair.1, to: &out, stack: &stack)
        } else {
          out.append(0x7D)  // '}'
          _ = stack.popLast()
        }
      }
    }

    return String(decoding: out, as: UTF8.self)
  }

  private static func appendOrPush(
    _ value: JSON,
    to out: inout [UInt8],
    stack: inout [FormatFrame]
  ) {
    switch value {
    case .string(let str):
      out.append(0x22)  // '"'
      out.append(contentsOf: jsonEscapeString(str).utf8)
      out.append(0x22)  // '"'
    case .int(let num):
      out.append(contentsOf: int64ToString(num).utf8)
    case .number(let num):
      out.append(contentsOf: formatJSONNumber(num).utf8)
    case .bool(let b):
      if b {
        out.append(0x74)  // 't'
        out.append(0x72)  // 'r'
        out.append(0x75)  // 'u'
        out.append(0x65)  // 'e'
      } else {
        out.append(0x66)  // 'f'
        out.append(0x61)  // 'a'
        out.append(0x6C)  // 'l'
        out.append(0x73)  // 's'
        out.append(0x65)  // 'e'
      }
    case .null:
      out.append(0x6E)  // 'n'
      out.append(0x75)  // 'u'
      out.append(0x6C)  // 'l'
      out.append(0x6C)  // 'l'
    case .array(let items):
      if items.isEmpty {
        out.append(0x5B)  // '['
        out.append(0x5D)  // ']'
      } else {
        out.append(0x5B)  // '['
        stack.append(.array(items, 0))
      }
    case .object(let pairs):
      let uniquePairs = deduplicateJSONPairs(pairs)
      if uniquePairs.isEmpty {
        out.append(0x7B)  // '{'
        out.append(0x7D)  // '}'
      } else {
        out.append(0x7B)  // '{'
        stack.append(.object(uniquePairs, 0))
      }
    }
  }

  /// Returns a copy with duplicate object keys resolved using last-wins
  /// semantics (preserving first-seen key order) across nested objects and
  /// arrays so lookup and serialization observe the same representation.
  public func deduplicatingObjectKeys() -> JSON {
    var stack: [DedupFrame] = []
    var current: JSON = self

    while true {
      let resolvedLeaf: JSON
      switch current {
      case .array(let items):
        if items.isEmpty {
          resolvedLeaf = .array([])
        } else {
          var built: [JSON] = []
          built.reserveCapacity(items.count)
          stack.append(
            DedupFrame(
              kind: .array,
              sourceArray: items,
              sourceObject: [],
              index: 0,
              builtArray: built,
              builtObject: []
            )
          )
          current = items[0]
          continue
        }
      case .object(let pairs):
        let uniquePairs = deduplicateJSONPairs(pairs)
        if uniquePairs.isEmpty {
          resolvedLeaf = .object([])
        } else {
          var built: [(String, JSON)] = []
          built.reserveCapacity(uniquePairs.count)
          stack.append(
            DedupFrame(
              kind: .object,
              sourceArray: [],
              sourceObject: uniquePairs,
              index: 0,
              builtArray: [],
              builtObject: built
            )
          )
          current = uniquePairs[0].1
          continue
        }
      default:
        resolvedLeaf = current
      }

      var completed = resolvedLeaf
      var hasNext = false
      while !stack.isEmpty {
        let topIndex = stack.count - 1
        switch stack[topIndex].kind {
        case .array:
          stack[topIndex].builtArray.append(completed)
          let nextIndex = stack[topIndex].index + 1
          stack[topIndex].index = nextIndex
          if nextIndex < stack[topIndex].sourceArray.count {
            current = stack[topIndex].sourceArray[nextIndex]
            hasNext = true
          } else {
            guard let finished = stack.popLast() else { return completed }
            completed = .array(finished.builtArray)
          }
        case .object:
          let currentIndex = stack[topIndex].index
          let key = stack[topIndex].sourceObject[currentIndex].0
          stack[topIndex].builtObject.append((key, completed))
          let nextIndex = currentIndex + 1
          stack[topIndex].index = nextIndex
          if nextIndex < stack[topIndex].sourceObject.count {
            current = stack[topIndex].sourceObject[nextIndex].1
            hasNext = true
          } else {
            guard let finished = stack.popLast() else { return completed }
            completed = .object(finished.builtObject)
          }
        }
        if hasNext {
          break
        }
      }

      if !hasNext {
        return completed
      }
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
  public typealias IntegerLiteralType = Int64

  public init(integerLiteral value: Int64) { self = .int(value) }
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
