//
//  View+RoundedFont.swift
//  SmartBrief
//

import SwiftUI
import UIKit

extension View {
    /// Uses SF Rounded for all SwiftUI text below this view.
    /// UIKit-drawn text needs `RoundedFontAppearance.apply()` as well.
    func roundedFont() -> some View {
        fontDesign(.rounded)
    }
}

/// Navigation titles and segmented controls are drawn by UIKit, so SwiftUI's font design does not reach them.
@MainActor
enum RoundedFontAppearance {
    /// Call once the app has launched and before its first view exists: appearance changes do not affect existing bars,
    /// and calling this from `App.init` makes the app lose its accent color.
    static func apply() {
        let bar = UINavigationBar.appearance()
        bar.largeTitleTextAttributes = [.font: font(.largeTitle, weight: .bold)]
        bar.titleTextAttributes = [.font: font(.headline, weight: .semibold)]

        let segments = UISegmentedControl.appearance()
        segments.setTitleTextAttributes([.font: font(.footnote, weight: .medium)], for: .normal)
        segments.setTitleTextAttributes([.font: font(.footnote, weight: .semibold)], for: .selected)
    }

    private static func font(_ style: UIFont.TextStyle, weight: UIFont.Weight) -> UIFont {
        let size = UIFont.preferredFont(forTextStyle: style).pointSize
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        guard let rounded = base.fontDescriptor.withDesign(.rounded) else { return base }
        return UIFont(descriptor: rounded, size: size)
    }
}
