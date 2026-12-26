//
//  AppRoute.swift
//  SmartBrief
//

import Foundation

enum AppRoute: Hashable {
    case transcript(UUID)
    case importMedia
    case processing
    case recording
}
