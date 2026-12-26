//
//  MSTheme+SmartBrief.swift
//  SmartBrief
//

import MoonStyle
import SwiftUI

extension MSTheme {
    /// Lime accent. In dark mode the accent is bright, so content on top of it is black.
    ///
    /// Reads the asset by name: `Color.accentColor` turns system blue when `UIAppearance` is used in the app's `init`.
    static let smartBrief = MSTheme(
        tint: Color("AccentColor"),
        onTint: Color(light: .white, dark: .black)
    )
}
