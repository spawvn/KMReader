//
// ReaderXHTMLParser.swift
//
//

import Foundation
import SwiftSoup

enum ReaderXHTMLParser {
  static nonisolated func textLength(from data: Data, baseURL: URL) -> Int? {
    guard let document = try? SwiftSoup.parse(EpubTextDecoder.decode(data), baseURL.absoluteString),
      let text = try? document.text()
    else { return nil }
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? nil : trimmed.count
  }
}
