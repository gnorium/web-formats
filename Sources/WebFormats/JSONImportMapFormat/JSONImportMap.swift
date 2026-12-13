import JSONFormat
import EmbeddedSwiftUtilities

/// Import map for ES module resolution
/// Conforms to the Import Maps specification: https://github.com/WICG/import-maps
public struct JSONImportMap: JSONImportMapFormattable, Sendable {
  let imports: [(String, String)]

  public init(imports: [(String, String)]) {
    self.imports = imports
  }

  public func format() -> String {
    let importPairs = imports.map { key, value in
      "\"\(jsonEscapeString(key))\":\"\(jsonEscapeString(value))\""
    }
    let importsJson = "{\"imports\":{\(stringJoin(importPairs, separator: ","))}}"
    return scriptSafeJSON(importsJson)
  }
}
