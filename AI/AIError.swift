//
//  AIError.swift
//  SmartBrief
//
//  Created by Huy Ton on 3/12/26.
//

import Foundation

enum AIError: Error {
    case unavailable(reason: UnavailableReason)
    case unsupportedLocale
    case contextWindowExceeded
    case contentBlocked
    case invalidOutput
    case unsupportedOutputType
    case engineFailure(message: String)
}
