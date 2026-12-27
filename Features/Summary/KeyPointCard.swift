//
//  KeyPointCard.swift
//  SmartBrief
//

import AtlasDesign
import SwiftUI

struct KeyPointCard: View {
    @Environment(\.adTheme) private var theme
    @Environment(\.adColors) private var colors
    @ScaledMetric(relativeTo: .body) private var tileSize = 36
    let number: Int
    let point: KeyPoint
    /// Opens the transcript where the lecture talks about this.
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            ADCard {
                HStack(alignment: .top, spacing: theme.spacing.medium) {
                    ADText(verbatim: "\(number)", style: .headline, color: \.tint)
                        .frame(width: tileSize, height: tileSize)
                        .background(colors.tintFill, in: .rect(cornerRadius: theme.shapes.medium, style: .continuous))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: theme.spacing.extraSmall) {
                        ADText(verbatim: point.title, weight: .semibold)
                        ADText(verbatim: point.detail, style: .subheadline, color: \.secondaryLabel)
                        if let start = point.start {
                            Label(RecordingTime.text(start), systemImage: "text.alignleft")
                                .font(.footnote.weight(.semibold))
                                .monospacedDigit()
                                .adForeground(\.tint)
                                .accessibilityLabel("At \(RecordingTime.text(start))")
                        }
                    }
                }
            }
        }
        .buttonStyle(.adPressable)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Shows this part of the transcript")
    }
}
