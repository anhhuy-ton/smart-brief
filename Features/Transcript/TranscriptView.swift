//
//  TranscriptView.swift
//  SmartBrief
//

import MoonStyle
import SwiftData
import SwiftUI

struct TranscriptView: View {
    @Query private var briefs: [Brief]

    init(briefID: UUID) {
        _briefs = Query(filter: #Predicate<Brief> { $0.id == briefID })
    }

    var body: some View {
        Group {
            if let brief = briefs.first {
                if brief.orderedSegments.isEmpty {
                    MSEmptyState(
                        systemImage: "text.alignleft",
                        title: "No transcript yet",
                        message: brief.failureMessage.map { "\($0)" } ?? "The transcript appears here once it is ready."
                    )
                } else {
                    List(brief.orderedSegments) { segment in
                        TranscriptSegmentRow(segment: segment)
                    }
                    .listStyle(.plain)
                }
            } else {
                MSEmptyState(systemImage: "questionmark.folder", title: "Brief not found")
            }
        }
        .navigationTitle(briefs.first?.title ?? "")
        .navigationBarTitleDisplayMode(.inline)
    }
}
