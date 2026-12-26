//
//  RecordButton.swift
//  SmartBrief
//

import MoonStyle
import SwiftUI

/// The app's main action, always within reach at the bottom of the Library.
struct RecordButton: View {
    @Environment(\.msTheme) private var theme
    @Environment(\.msColors) private var colors
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: theme.spacing.small) {
                Image(systemName: "mic.fill")
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundStyle(colors.onTint)
                    .frame(width: 92, height: 92)
                    .background(colors.tint, in: Circle())
                MSText("Record a lecture", style: .subheadline, weight: .semibold)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Record a lecture")
        .accessibilityAddTraits(.isButton)
        .frame(maxWidth: .infinity)
        .padding(.vertical, theme.spacing.medium)
        .background(.bar)
    }
}
