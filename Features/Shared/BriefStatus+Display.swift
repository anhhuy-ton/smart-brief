//
//  BriefStatus+Display.swift
//  SmartBrief
//

import Foundation

extension BriefStatus {
    var title: String {
        switch self {
        case .importing: String(localized: "Importing")
        case .transcribing: String(localized: "Transcribing")
        case .ready: String(localized: "Ready")
        case .failed: String(localized: "Failed")
        }
    }
}
