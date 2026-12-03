//
//  ProviderAvailability.swift
//  SmartBrief
//
//  Created by Huy Ton on 3/12/26.
//

import Foundation

enum ProviderAvailability: Equatable {
    case available
    case needsDownload
    case unavailable(reason: UnavailableReason)
}
