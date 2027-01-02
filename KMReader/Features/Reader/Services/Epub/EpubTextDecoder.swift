//
// EpubTextDecoder.swift
//
//

import Foundation

/// Decodes EPUB chapters and stylesheets. UTF-16 is accepted only with a byte order mark or
/// an ASCII opening character, because almost any bytes of even length decode as UTF-16.
nonisolated enum EpubTextDecoder {
  static func decode(_ data: Data) -> String {
    let head = [UInt8](data.prefix(4))
    if head.starts(with: [0xEF, 0xBB, 0xBF]) {
      return String(decoding: data.dropFirst(3), as: UTF8.self)
    }
    if let encoding = utf16Encoding(head), let text = String(data: data, encoding: encoding) {
      return text
    }
    if let text = String(data: data, encoding: .utf8) {
      return text
    }
    if let encoding = declaredEncoding(in: data), let text = String(data: data, encoding: encoding) {
      return text
    }
    return String(data: data, encoding: .windowsCP1252)
      ?? String(decoding: data, as: UTF8.self)
  }

  private static func utf16Encoding(_ head: [UInt8]) -> String.Encoding? {
    guard head.count >= 2 else { return nil }
    switch (head[0], head[1]) {
    case (0xFF, 0xFE), (0xFE, 0xFF): return .utf16
    case (0, 1...0x7F): return .utf16BigEndian
    case (1...0x7F, 0): return .utf16LittleEndian
    default: return nil
    }
  }

  /// Reads an XML declaration, a `<meta>` charset or a CSS `@charset` rule.
  private static func declaredEncoding(in data: Data) -> String.Encoding? {
    guard let head = String(data: data.prefix(declarationSearchLength), encoding: .isoLatin1),
      let match = head.firstMatch(of: /(?i)(?:encoding\s*=\s*|charset\s*=?\s*)["']?\s*([a-z0-9._:-]+)/)
    else { return nil }
    let name = match.output.1.lowercased()
    let encoding = CFStringConvertIANACharSetNameToEncoding((supersets[name] ?? name) as CFString)
    guard encoding != kCFStringEncodingInvalidId else { return nil }
    return String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(encoding))
  }

  private static let declarationSearchLength = 1024

  /// Browsers read these names as the larger character set that real files use.
  private static let supersets = [
    "iso-8859-1": "windows-1252",
    "latin1": "windows-1252",
    "us-ascii": "windows-1252",
    "gb2312": "gb18030",
    "gbk": "gb18030",
    "shift_jis": "windows-31j",
    "shift-jis": "windows-31j",
    "x-sjis": "windows-31j",
  ]
}
