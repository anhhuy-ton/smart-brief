//
//  Midnight.swift
//  SmartBrief
//
//  Colors from Xcode's Midnight editor theme, all meant for a black background.
//  Built into both the app and the widget extension.
//

import SwiftUI

nonisolated enum Midnight {
    /// Numbers. The app's accent: the AccentColor asset has the same value.
    static let violet = Color(red: 0.469, green: 0.426, blue: 1)
    /// Comments.
    static let leaf = Color(red: 0.255, green: 0.801, blue: 0.27)
    /// System types.
    static let blue = Color(red: 0, green: 0.626, blue: 1)
    /// Strings.
    static let red = Color(red: 1, green: 0.171, blue: 0.219)
    /// Warning markers.
    static let amber = Color(red: 0.937, green: 0.718, blue: 0.349)
}
