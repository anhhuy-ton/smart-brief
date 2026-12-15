//
//  BriefSource+Display.swift
//  SmartBrief
//

import Foundation

extension BriefSource {
    var systemImage: String {
        switch self {
        case .file: "doc.fill"
        case .photos: "photo.on.rectangle"
        case .recording: "mic.fill"
        }
    }

    var importTitle: String {
        switch self {
        case .file: String(localized: "Imported file")
        case .photos: String(localized: "Video from Photos")
        case .recording: String(localized: "Recording")
        }
    }
}
