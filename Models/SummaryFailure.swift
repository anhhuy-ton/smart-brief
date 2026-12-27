//
//  SummaryFailure.swift
//  SmartBrief
//
//  Why a transcript has no summary. Stored on the Brief as a code,
//  like ImportFailure. The transcript is never affected.
//

import Foundation

nonisolated enum SummaryFailure: String, Codable, Sendable, CaseIterable {
    case cancelled
    case turnedOff
    case modelNotReady
    case unsupportedDevice
    case unsupportedLanguage
    case blocked
    case failed
}
