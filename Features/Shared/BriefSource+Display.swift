//
//  BriefSource+Display.swift
//  SmartBrief
//

import Foundation
import AtlasDesign

extension BriefSource {
    var systemImage: String {
        switch self {
        case .file: "doc.fill"
        case .photos: "photo.on.rectangle"
        case .recording: "mic.fill"
        }
    }

    var tileColor: ADIconTileColor {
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
