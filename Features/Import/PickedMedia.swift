//
//  PickedMedia.swift
//  SmartBrief
//

import Foundation

/// A file chosen in the import sheet, before the user taps Start.
struct PickedMedia: Equatable {
    let url: URL
    let source: BriefSource
    let suggestedTitle: String

    init(url: URL, source: BriefSource) {
        self.url = url
        self.source = source
        suggestedTitle = url.deletingPathExtension().lastPathComponent
    }

    /// Photos videos are copied into tmp by `PickedMovie`; files from Files are not ours to delete.
    var isTemporaryCopy: Bool {
        source == .photos
    }

    func discardTemporaryCopy() {
        guard isTemporaryCopy else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
