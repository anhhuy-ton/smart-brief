//
//  ImportRequest.swift
//  SmartBrief
//

import Foundation

/// What the user picked in the import sheet.
struct ImportRequest: Equatable {
    let url: URL
    let title: String
    let source: BriefSource
    let locale: Locale
    /// True when `url` is a temporary copy the app made (a Photos video).
    /// The job deletes it once the import ends, however it ends.
    var deletesFileWhenDone = false
}
