import JSONFormat
import EmbeddedSwiftUtilities

/// Import map for ES module resolution
/// Conforms to the Import Maps specification: https://github.com/WICG/import-maps
public struct JSONImportMap: JSONImportMapFormattable, Sendable {
  let imports: [(String, String)]
  let integrity: [(String, String)]

  public init(imports: [(String, String)], integrity: [(String, String)] = []) {
    self.imports = Self.deduplicate(imports)
    self.integrity = Self.deduplicate(integrity)
  }

  private static func deduplicate(_ pairs: [(String, String)]) -> [(String, String)] {
    guard pairs.count > 1 else { return pairs }
    var result: [(String, String)] = []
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

  public func format() -> String {
    let importPairs = imports.map { key, value in
      stringJoin(["\"", jsonEscapeString(key), "\":\"", jsonEscapeString(value), "\""], separator: "")
    }
    var sections: [String] = [
      stringJoin(["\"imports\":{", stringJoin(importPairs, separator: ","), "}"], separator: "")
    ]
    if !integrity.isEmpty {
      let integrityPairs = integrity.map { url, digest in
        stringJoin(["\"", jsonEscapeString(url), "\":\"", jsonEscapeString(digest), "\""], separator: "")
      }
      sections.append(
        stringJoin(["\"integrity\":{", stringJoin(integrityPairs, separator: ","), "}"], separator: ""))
    }
    let importsJson = stringJoin(["{", stringJoin(sections, separator: ","), "}"], separator: "")
    return scriptSafeJSON(importsJson)
  }
}
