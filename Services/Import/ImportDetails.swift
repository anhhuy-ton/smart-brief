//
//  ImportDetails.swift
//  SmartBrief
//

import Foundation

/// What the Processing screen shows about the running import.
struct ImportDetails: Equatable {
    let title: String
    let source: BriefSource
    let locale: Locale
}
