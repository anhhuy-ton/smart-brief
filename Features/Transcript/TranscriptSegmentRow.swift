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
            Text(verbatim: RecordingTime.text(segment.start))
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(Midnight.violet)
            ADText(verbatim: segment.text)
        }
    }
}
