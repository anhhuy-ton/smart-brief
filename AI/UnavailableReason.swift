//
//  UnavailableReason.swift
//  SmartBrief
//
//  Created by Huy Ton on 3/12/26.
//

import Foundation

nonisolated enum UnavailableReason: Sendable, Equatable {
    case unsupportedDevice
    case unsupportedLocale
    case disabledByUser
    case modelNotReady
}
