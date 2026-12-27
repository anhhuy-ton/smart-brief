//
//  LanguageModelProviding+Availability.swift
//  SmartBrief
//

import Foundation

nonisolated extension LanguageModelProviding {
    /// Throws the reason when the model cannot be used right now.
    func requireAvailable(for locale: Locale) async throws {
        switch await availability(for: locale) {
        case .available: return
        case .needsDownload: throw AIError.unavailable(reason: .modelNotReady)
        case .unavailable(let reason): throw AIError.unavailable(reason: reason)
        }
    }
}
