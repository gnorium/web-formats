import EmbeddedSwiftUtilities

public func prettifyJSON(_ json: String, indent: Int = 0) -> String {
  let bytes = Array(json.utf8)
  var out: [UInt8] = []
  out.reserveCapacity(bytes.count + bytes.count / 4)
  var currentIndent = max(0, indent)
  var inString = false
  var escaped = false

  func appendIndent(_ level: Int) {
    for _ in 0..<level {
      out.append(0x20)
      out.append(0x20)
    }
  }

  // Raw UTF-8 bytes preserve multi-byte characters without mojibake or ICU calls.
  for byte in bytes {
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
      inString.toggle()
      out.append(0x22)
      continue
    }

    if inString {
      out.append(byte)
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
    case 0x20:  // space
      if out.last == 0x20 { continue }
      out.append(0x20)
    default:
      out.append(byte)
    }
  }

  return String(decoding: out, as: UTF8.self)
}
