//
//  UnavailableReason.swift
//  SmartBrief
//
//  Created by Huy Ton on 3/12/26.
//

import Foundation

enum UnavailableReason: Equatable {
    case unsupportedDevice
    case unsupportedLocale
    case disabledByUser
    case modelNotReady
}
