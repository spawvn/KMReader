//
// LocalCoverSources.swift
//
//

import Foundation

/// The book whose first page each local series, collection and read list shows as its cover.
nonisolated struct LocalCoverSources: Sendable {
  var seriesCovers: [String: String] = [:]
  var collectionCovers: [String: String] = [:]
  var readListCovers: [String: String] = [:]

  /// Thumbnails that no longer match: another book became the cover, or that book's file
  /// was replaced. A new series is left out, since its cover was never generated.
  func outdatedThumbnails(
    since before: LocalCoverSources, replacedBookIds: Set<String>
  ) -> [(id: String, type: ThumbnailType)] {
    func outdated(_ covers: [String: String], _ previous: [String: String]) -> [String] {
      covers.filter { $0.value != previous[$0.key] || replacedBookIds.contains($0.value) }.map(\.key)
    }
    return outdated(seriesCovers, before.seriesCovers)
      .filter { before.seriesCovers[$0] != nil }.map { ($0, .series) }
      + outdated(collectionCovers, before.collectionCovers).map { ($0, .collection) }
      + outdated(readListCovers, before.readListCovers).map { ($0, .readlist) }
  }
}
