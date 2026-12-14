import JSONFormat
import EmbeddedSwiftUtilities

/// Import map for ES module resolution
/// Conforms to the Import Maps specification: https://github.com/WICG/import-maps
public struct JSONImportMap: JSONImportMapFormattable, Sendable {
  let imports: [(String, String)]
  let integrity: [(String, String)]

  public init(imports: [(String, String)], integrity: [(String, String)] = []) {
    self.imports = imports
    self.integrity = integrity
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
