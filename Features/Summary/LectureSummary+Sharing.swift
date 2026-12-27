//
//  LectureSummary+Sharing.swift
//  SmartBrief
//

import Foundation

extension LectureSummary {
    /// Plain text that also reads well as Markdown.
    var sharedText: String {
        let lines = points.map { point in
            let time = point.start.map { " (\(RecordingTime.text($0)))" } ?? ""
            return "- **\(point.title)**\(time): \(point.detail)"
        }
        return (["# \(title)", "", sentence, ""] + lines).joined(separator: "\n")
    }
}
