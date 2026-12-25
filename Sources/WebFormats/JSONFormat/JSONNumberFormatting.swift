/// Formats a `Double` as an RFC 8259 JSON number preserving exact IEEE 754
/// round-trip precision for every finite value. Non-finite values (`NaN`,
/// `±infinity`) serialize as `null`.
internal func formatJSONNumber(_ value: Double) -> String {
  guard value.isFinite else { return "null" }
  #if !CLIENT
    return String(value)
  #else
    return formatJSONNumberEmbedded(value)
  #endif
}

/// Embedded-Swift / WASM-safe shortest-round-trip IEEE 754 `Double` formatter
/// implementing Burger–Dybvig (Dragon4) using exact base-2^32 unsigned integer
/// arithmetic. Avoids all Unicode/normalization/Foundation/stdlib formatting
/// entry points unavailable under WASI Embedded Swift.
internal func formatJSONNumberEmbedded(_ value: Double) -> String {
  guard value.isFinite else { return "null" }

  let bits = value.bitPattern
  let isNegative = (bits >> 63) != 0
  let rawExp = Int((bits >> 52) & 0x7FF)
  let rawMant = bits & 0x000F_FFFF_FFFF_FFFF

  if rawExp == 0 && rawMant == 0 {
    return isNegative ? "-0.0" : "0.0"
  }

  let isEven = (rawMant & 1) == 0
  let m: UInt64
  let e: Int
  let lowerBoundaryIsCloser: Bool
  if rawExp == 0 {
    m = rawMant
    e = -1074
    lowerBoundaryIsCloser = false
  } else {
    m = (UInt64(1) << 52) | rawMant
    e = rawExp - 1075
    lowerBoundaryIsCloser = (rawMant == 0 && rawExp > 1)
  }

  let bitWidth = 64 - m.leadingZeroBitCount
  let p2 = (bitWidth - 1) + e
  // Floor estimate of p2 * log10(2), using 78913 / 2^18 ≈ 0.301029205.
  // |p2| <= 1074, so |p2 * 78913| <= 84,752,562 (fits safely in 32-bit Int on wasm32).
  let prod = p2 * 78913
  var k = prod >= 0 ? (prod >> 18) : -(((-prod) + 262143) >> 18)

  var rShift: Int
  var sShift: Int
  var mPlusShift: Int
  var mMinusShift: Int
  if e >= 0 {
    if !lowerBoundaryIsCloser {
      rShift = e + 1
      sShift = 1
      mPlusShift = e
      mMinusShift = e
    } else {
      rShift = e + 2
      sShift = 2
      mPlusShift = e + 1
      mMinusShift = e
    }
  } else {
    if !lowerBoundaryIsCloser {
      rShift = 1
      sShift = 1 - e
      mPlusShift = 0
      mMinusShift = 0
    } else {
      rShift = 2
      sShift = 2 - e
      mPlusShift = 1
      mMinusShift = 0
    }
  }

  var r: BigUInt
  var s: BigUInt
  var mPlus: BigUInt
  var mMinus: BigUInt
  if k > 0 {
    sShift += k
    r = BigUInt(m)
    s = BigUInt.pow5(k)
    mPlus = BigUInt(1)
    mMinus = BigUInt(1)
  } else if k < 0 {
    let negK = -k
    rShift += negK
    mPlusShift += negK
    mMinusShift += negK
    let p5 = BigUInt.pow5(negK)
    r = BigUInt.multiply(p5, BigUInt(m))
    s = BigUInt(1)
    mPlus = p5
    mMinus = p5
  } else {
    r = BigUInt(m)
    s = BigUInt(1)
    mPlus = BigUInt(1)
    mMinus = BigUInt(1)
  }

  var common = rShift < sShift ? rShift : sShift
  if mPlusShift < common { common = mPlusShift }
  if mMinusShift < common { common = mMinusShift }
  if common > 0 {
    rShift -= common
    sShift -= common
    mPlusShift -= common
    mMinusShift -= common
  }

  r.shiftLeft(rShift)
  s.shiftLeft(sShift)
  mPlus.shiftLeft(mPlusShift)
  mMinus.shiftLeft(mMinusShift)

  while exceedsHigh(r, mPlus, s, isEven: isEven) {
    s.multiply(by: 10)
    k += 1
  }
  while true {
    var r10 = r
    r10.multiply(by: 10)
    var mPlus10 = mPlus
    mPlus10.multiply(by: 10)
    if exceedsHigh(r10, mPlus10, s, isEven: isEven) {
      break
    }
    r = r10
    mPlus = mPlus10
    mMinus.multiply(by: 10)
    k -= 1
  }

  var digits: [UInt8] = []
  digits.reserveCapacity(18)
  while true {
    r.multiply(by: 10)
    mPlus.multiply(by: 10)
    mMinus.multiply(by: 10)
    let q = r.divModSingleDigit(by: s)
    let lowCmp = BigUInt.compare(r, mMinus)
    let low = isEven ? lowCmp <= 0 : lowCmp < 0
    let highCmp = BigUInt.compare(BigUInt.add(r, mPlus), s)
    let high = isEven ? highCmp >= 0 : highCmp > 0
    if low && !high {
      digits.append(q)
      break
    } else if high && !low {
      digits.append(q + 1)
      break
    } else if low && high {
      var r2 = r
      r2.shiftLeft(1)
      let midCmp = BigUInt.compare(r2, s)
      if midCmp < 0 {
        digits.append(q)
      } else if midCmp > 0 {
        digits.append(q + 1)
      } else {
        digits.append((q & 1) == 0 ? q : q + 1)
      }
      break
    } else {
      digits.append(q)
    }
  }

  var out: [UInt8] = []
  out.reserveCapacity(24)
  if isNegative {
    out.append(45)  // '-'
  }

  let exp10 = k - 1
  if exp10 >= -4 && exp10 < 16 {
    if k >= digits.count {
      for d in digits { out.append(48 + d) }
      var zeros = k - digits.count
      while zeros > 0 {
        out.append(48)  // '0'
        zeros -= 1
      }
      out.append(46)  // '.'
      out.append(48)  // '0'
    } else if k > 0 {
      for i in 0..<k { out.append(48 + digits[i]) }
      out.append(46)  // '.'
      for i in k..<digits.count { out.append(48 + digits[i]) }
    } else {
      out.append(48)  // '0'
      out.append(46)  // '.'
      var zeros = -k
      while zeros > 0 {
        out.append(48)  // '0'
        zeros -= 1
      }
      for d in digits { out.append(48 + d) }
    }
  } else {
    out.append(48 + digits[0])
    if digits.count > 1 {
      out.append(46)  // '.'
      for i in 1..<digits.count { out.append(48 + digits[i]) }
    }
    out.append(101)  // 'e'
    let absExp: Int
    if exp10 >= 0 {
      out.append(43)  // '+'
      absExp = exp10
    } else {
      out.append(45)  // '-'
      absExp = -exp10
    }
    if absExp < 10 {
      out.append(48)  // '0'
      out.append(UInt8(48 + absExp))
    } else {
      var expDigits: [UInt8] = []
      var n = absExp
      while n > 0 {
        expDigits.append(UInt8(48 + (n % 10)))
        n /= 10
      }
      var i = expDigits.count - 1
      while i >= 0 {
        out.append(expDigits[i])
        i -= 1
      }
    }
  }

  return String(decoding: out, as: UTF8.self)
}

private func exceedsHigh(_ r: BigUInt, _ mPlus: BigUInt, _ s: BigUInt, isEven: Bool) -> Bool {
  let cmp = BigUInt.compare(BigUInt.add(r, mPlus), s)
  return isEven ? cmp >= 0 : cmp > 0
}

private struct BigUInt {
  // Little-endian base 2^32 limbs, normalized without trailing zero limbs (0 is []).
  var limbs: [UInt32]

  init(_ value: UInt64) {
    let low = UInt32(truncatingIfNeeded: value)
    let high = UInt32(truncatingIfNeeded: value >> 32)
    if high != 0 {
      self.limbs = [low, high]
    } else if low != 0 {
      self.limbs = [low]
    } else {
      self.limbs = []
    }
  }

  private init(limbs: [UInt32]) {
    var trimmed = limbs
    while let last = trimmed.last, last == 0 {
      _ = trimmed.popLast()
    }
    self.limbs = trimmed
  }

  mutating func shiftLeft(_ bits: Int) {
    if bits <= 0 || limbs.isEmpty { return }
    let wordShift = bits >> 5
    let bitShift = bits & 31
    var out = [UInt32](repeating: 0, count: wordShift)
    out.reserveCapacity(wordShift + limbs.count + 1)
    if bitShift == 0 {
      out.append(contentsOf: limbs)
    } else {
      var carry: UInt32 = 0
      let invShift = 32 - bitShift
      for limb in limbs {
        out.append((limb << bitShift) | carry)
        carry = limb >> invShift
      }
      if carry != 0 {
        out.append(carry)
      }
    }
    self.limbs = out
  }

  mutating func multiply(by factor: UInt32) {
    if factor == 0 || limbs.isEmpty {
      limbs = []
      return
    }
    if factor == 1 { return }
    var carry: UInt64 = 0
    let f = UInt64(factor)
    for i in 0..<limbs.count {
      let prod = UInt64(limbs[i]) * f + carry
      limbs[i] = UInt32(truncatingIfNeeded: prod)
      carry = prod >> 32
    }
    if carry != 0 {
      limbs.append(UInt32(truncatingIfNeeded: carry))
    }
  }

  static func multiply(_ a: BigUInt, _ b: BigUInt) -> BigUInt {
    if a.limbs.isEmpty || b.limbs.isEmpty { return BigUInt(0) }
    var out = [UInt32](repeating: 0, count: a.limbs.count + b.limbs.count)
    for i in 0..<a.limbs.count {
      let ai = UInt64(a.limbs[i])
      if ai == 0 { continue }
      var carry: UInt64 = 0
      for j in 0..<b.limbs.count {
        let sum = UInt64(out[i + j]) + ai * UInt64(b.limbs[j]) + carry
        out[i + j] = UInt32(truncatingIfNeeded: sum)
        carry = sum >> 32
      }
      out[i + b.limbs.count] = UInt32(truncatingIfNeeded: UInt64(out[i + b.limbs.count]) + carry)
    }
    return BigUInt(limbs: out)
  }

  static func pow5(_ exp: Int) -> BigUInt {
    var result = BigUInt(1)
    var base = BigUInt(5)
    var n = exp
    while n > 0 {
      if (n & 1) != 0 {
        result = multiply(result, base)
      }
      n >>= 1
      if n > 0 {
        base = multiply(base, base)
      }
    }
    return result
  }

  static func add(_ a: BigUInt, _ b: BigUInt) -> BigUInt {
    let n = a.limbs.count > b.limbs.count ? a.limbs.count : b.limbs.count
    var out: [UInt32] = []
    out.reserveCapacity(n + 1)
    var carry: UInt64 = 0
    for i in 0..<n {
      let av = i < a.limbs.count ? UInt64(a.limbs[i]) : 0
      let bv = i < b.limbs.count ? UInt64(b.limbs[i]) : 0
      let sum = av + bv + carry
      out.append(UInt32(truncatingIfNeeded: sum))
      carry = sum >> 32
    }
    if carry != 0 {
      out.append(UInt32(truncatingIfNeeded: carry))
    }
    return BigUInt(limbs: out)
  }

  static func compare(_ a: BigUInt, _ b: BigUInt) -> Int {
    if a.limbs.count != b.limbs.count {
      return a.limbs.count < b.limbs.count ? -1 : 1
    }
    var i = a.limbs.count - 1
    while i >= 0 {
      if a.limbs[i] != b.limbs[i] {
        return a.limbs[i] < b.limbs[i] ? -1 : 1
      }
      i -= 1
    }
    return 0
  }

  mutating func subtract(_ other: BigUInt) {
    var borrow: UInt64 = 0
    for i in 0..<limbs.count {
      let av = UInt64(limbs[i])
      let bv = i < other.limbs.count ? UInt64(other.limbs[i]) : 0
      let sub = bv + borrow
      if av >= sub {
        limbs[i] = UInt32(truncatingIfNeeded: av - sub)
        borrow = 0
      } else {
        limbs[i] = UInt32(truncatingIfNeeded: (UInt64(1) << 32) + av - sub)
        borrow = 1
      }
    }
    while let last = limbs.last, last == 0 {
      _ = limbs.popLast()
    }
  }

  mutating func divModSingleDigit(by divisor: BigUInt) -> UInt8 {
    var q: UInt8 = 0
    while BigUInt.compare(self, divisor) >= 0 {
      subtract(divisor)
      q += 1
    }
    return q
  }
}
