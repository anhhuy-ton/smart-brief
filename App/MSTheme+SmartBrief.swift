//
//  MSTheme+SmartBrief.swift
//  SmartBrief
//

import MoonStyle
import SwiftUI

extension MSTheme {
    /// Xcode's Midnight colors. The app is always dark (`UIUserInterfaceStyle` in Info.plist).
    static let smartBrief = MSTheme(
        tint: Midnight.violet,
        onTint: .white,
        status: MSStatusColors(
            success: Midnight.leaf,
            warning: Midnight.amber,
            destructive: Midnight.red,
            info: Midnight.blue
        )
    )
}
