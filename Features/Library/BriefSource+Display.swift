//
//  BriefSource+Display.swift
//  SmartBrief
//

extension BriefSource {
    var systemImage: String {
        switch self {
        case .file: "doc.fill"
        case .photos: "photo.on.rectangle"
        case .recording: "mic.fill"
        }
    }
}
