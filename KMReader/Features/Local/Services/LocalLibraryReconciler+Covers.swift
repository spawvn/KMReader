//
// LocalLibraryReconciler+Covers.swift
//
//

import Foundation

extension LocalLibraryReconciler {
  /// Regenerates the series, collection and read list covers that a catalog change left behind.
  func refreshCovers(
    since before: LocalCoverSources, replacedBookIds: Set<String> = [], database: DatabaseOperator
  ) async {
    let current = await database.fetchLocalCoverSources(instanceId: LocalInstance.instanceId)
    for thumbnail in current.outdatedThumbnails(since: before, replacedBookIds: replacedBookIds) {
      try? await ThumbnailCache.refreshThumbnail(id: thumbnail.id, type: thumbnail.type)
    }
  }
}
