//
//  LibraryView.swift
//  SmartBrief
//

import MoonStyle
import SwiftData
import SwiftUI

struct LibraryView: View {
    @Query(sort: \Brief.createdAt, order: .reverse) private var briefs: [Brief]
    @ObservedObject var importJob: ImportJob
    let onSelect: (UUID) -> Void
    let onImport: () -> Void
    let onDelete: (UUID) -> Void

    var body: some View {
        Group {
            if briefs.isEmpty {
                MSEmptyState(
                    systemImage: "waveform",
                    title: "No briefs yet",
                    message: "Import a lecture or meeting recording to get a transcript.",
                    action: MSButtonAction("Import", handler: onImport)
                )
            } else {
                List {
                    ForEach(briefs) { brief in
                        LibraryRow(brief: brief) { onSelect(brief.id) }
                    }
                    .onDelete { offsets in
                        offsets.map { briefs[$0].id }.forEach(onDelete)
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Library")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(action: onImport) {
                    Label("Import", systemImage: "plus")
                }
                .disabled(importJob.isRunning)
            }
        }
    }
}
