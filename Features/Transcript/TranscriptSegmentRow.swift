//
//  TranscriptSegmentRow.swift
//  SmartBrief
//

import AtlasDesign
import SwiftUI

struct TranscriptSegmentRow: View {
    @Environment(\.adTheme) private var theme
    let segment: BriefSegment

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: theme.spacing.small) {
            Text(verbatim: timestamp)
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(Midnight.violet)
            ADText(verbatim: segment.text)
        }
    }

    private var timestamp: String {
        Duration.seconds(segment.start).formatted(.time(pattern: .minuteSecond))
    }
}
