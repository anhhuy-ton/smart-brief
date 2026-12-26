//
//  BriefSource+Display.swift
//  SmartBrief
//

import Foundation
import MoonStyle

extension BriefSource {
    var systemImage: String {
        switch self {
        case .file: "doc.fill"
        case .photos: "photo.on.rectangle"
        case .recording: "mic.fill"
        }
    }

    var tileColor: MSIconTileColor {
        switch self {
        case .file: .indigo
        case .photos: .blue
        case .recording: .pink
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
