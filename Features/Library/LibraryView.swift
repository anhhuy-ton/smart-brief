//
//  LibraryView.swift
//  SmartBrief
//

import MoonStyle
import SwiftData
import SwiftUI

struct LibraryView: View {
    @Query(sort: \Brief.createdAt, order: .reverse) private var briefs: [Brief]
    let onSelect: (UUID) -> Void

    var body: some View {
        Group {
            if briefs.isEmpty {
                MSEmptyState(
                    systemImage: "waveform",
                    title: "No briefs yet",
                    message: "Import a lecture or meeting recording to get a transcript."
                )
            } else {
                List(briefs) { brief in
                    LibraryRow(brief: brief) { onSelect(brief.id) }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Library")
    }
}

#Preview("Empty") {
    NavigationStack {
        LibraryView { _ in }
    }
    .modelContainer(for: [Brief.self, BriefSegment.self], inMemory: true)
    .msTheme(.standard)
}
