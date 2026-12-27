//
//  AppRoute.swift
//  SmartBrief
//

import Foundation

enum AppRoute: Hashable {
    case summary(UUID)
    /// `start` is the time to open at, in seconds.
    case transcript(UUID, start: TimeInterval? = nil)
    case quiz(UUID)
    case importMedia
    case processing
    case recording
}
