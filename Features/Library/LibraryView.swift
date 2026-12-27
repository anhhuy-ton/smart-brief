//
//  LibraryView.swift
//  SmartBrief
//

import AtlasDesign
import SwiftData
import SwiftUI

struct LibraryView: View {
    @Query(sort: \Brief.createdAt, order: .reverse) private var briefs: [Brief]
    @ObservedObject var importJob: ImportJob
    @ObservedObject var recorder: RecordingController
    let onSelect: (UUID) -> Void
    let onImport: () -> Void
    let onRecord: () -> Void
    let onSaveRecording: (UnfinishedRecording) -> Void
    let onContinueRecording: (UnfinishedRecording) -> Void
    let onDelete: (UUID) -> Void

    var body: some View {
        Group {
            if briefs.isEmpty && recorder.unfinished.isEmpty {
                ADEmptyState(
                    systemImage: "waveform",
                    title: "No briefs yet",
                    message: "Record a lecture, or import one, to get a transcript.",
                    action: ADButtonAction("Import", handler: onImport)
                )
            } else {
                GroupedList {
                    ForEach(recorder.unfinished) { recording in
                        Section {
                            UnfinishedRecordingRow(
                                recording: recording,
                                onSave: { onSaveRecording(recording) },
                                onContinue: { onContinueRecording(recording) },
                                onDiscard: { recorder.discard(recording) }
                            )
                        }
                    }
                    .disabled(recorder.state != .idle)
                    ForEach(briefs) { brief in
                        LibraryRow(brief: brief) { onSelect(brief.id) }
                    }
                    .onDelete { offsets in
                        offsets.map { briefs[$0].id }.forEach(onDelete)
                    }
                }
            }
        }
        .adBackground(\.groupedBackground)
        .navigationTitle("Library")
        .safeAreaInset(edge: .bottom, spacing: 0) { RecordButton(action: onRecord) }
        .task { await recorder.loadUnfinished() }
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
