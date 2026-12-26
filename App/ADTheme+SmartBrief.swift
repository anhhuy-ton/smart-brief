//
//  ADTheme+SmartBrief.swift
//  SmartBrief
//

import AtlasDesign
import SwiftUI

extension ADTheme {
    /// Xcode's Midnight colors. The app is always dark (`UIUserInterfaceStyle` in Info.plist).
    static let smartBrief = ADTheme(
        tint: Midnight.violet,
        onTint: .white,
        status: ADStatusColors(
            success: Midnight.leaf,
            warning: Midnight.amber,
            destructive: Midnight.red,
            info: Midnight.blue
        )
    )
}
