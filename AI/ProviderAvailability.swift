//
//  ProviderAvailability.swift
//  SmartBrief
//
//  Created by Huy Ton on 3/12/26.
//

import Foundation

nonisolated enum ProviderAvailability: Sendable, Equatable {
    case available
    case needsDownload
    case unavailable(reason: UnavailableReason)
}
