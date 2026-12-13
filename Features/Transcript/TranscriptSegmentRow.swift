//
//  TranscriptSegmentRow.swift
//  SmartBrief
//

import MoonStyle
import SwiftUI

struct TranscriptSegmentRow: View {
    @Environment(\.msTheme) private var theme
    let segment: BriefSegment

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: theme.spacing.small) {
            MSText(verbatim: timestamp, style: .caption1, color: \.secondaryLabel)
                .monospacedDigit()
            MSText(verbatim: segment.text)
        }
    }

    private var timestamp: String {
        Duration.seconds(segment.start).formatted(.time(pattern: .minuteSecond))
    }
}
