import EmbeddedSwiftUtilities

public func prettifyJSON(_ json: String, indent: Int = 0) -> String {
  let maxIndentDepth = 64
  let bytes = Array(json.utf8)
  var out: [UInt8] = []
  out.reserveCapacity(bytes.count + bytes.count / 4)
  var currentIndent = max(0, min(indent, maxIndentDepth))
  var inString = false
  var escaped = false

  func appendIndent(_ level: Int) {
    let clamped = min(max(0, level), maxIndentDepth)
    for _ in 0..<clamped {
      out.append(0x20)
      out.append(0x20)
    }
  }

  // Raw UTF-8 bytes preserve multi-byte characters without mojibake or ICU calls.
  for byte in bytes {
    if inString {
      if escaped {
        out.append(byte)
        escaped = false
        continue
      }
      if byte == 0x5C {  // \
        escaped = true
        out.append(0x5C)
        continue
      }
      if byte == 0x22 {  // "
        inString = false
      }
      out.append(byte)
      continue
    }

    if byte == 0x22 {  // "
      inString = true
      out.append(0x22)
      continue
    }

    switch byte {
    case 0x7B, 0x5B:  // { [
      out.append(byte)
      out.append(0x0A)
      currentIndent += 1
      appendIndent(currentIndent)
    case 0x7D, 0x5D:  // } ]
      out.append(0x0A)
      currentIndent = max(0, currentIndent - 1)
      appendIndent(currentIndent)
      out.append(byte)
    case 0x2C:  // ,
      out.append(0x2C)
      out.append(0x0A)
      appendIndent(currentIndent)
    case 0x3A:  // :
      out.append(0x3A)
      out.append(0x20)
    case 0x20, 0x09, 0x0A, 0x0D:  // insignificant JSON whitespace outside strings
      continue
    default:
      out.append(byte)
    }
  }

  return String(decoding: out, as: UTF8.self)
}
