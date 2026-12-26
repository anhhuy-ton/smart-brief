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
            Text(verbatim: timestamp)
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(Midnight.violet)
            MSText(verbatim: segment.text)
        }
    }

    private var timestamp: String {
        Duration.seconds(segment.start).formatted(.time(pattern: .minuteSecond))
    }
}
