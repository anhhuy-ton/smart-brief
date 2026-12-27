//
//  AudioFilesView.swift
//  SmartBrief
//

import AtlasDesign
import SwiftData
import SwiftUI

/// Audio that can be deleted because its transcript is ready, largest first.
struct AudioFilesView: View {
    @Environment(\.adColors) private var colors
    @Query private var briefs: [Brief]
    @ObservedObject var model: StorageViewModel
    @State private var pending: Brief?
    @State private var isConfirming = false

    init(model: StorageViewModel) {
        self.model = model
        let ready = BriefStatus.ready.rawValue
        _briefs = Query(filter: #Predicate<Brief> { $0.statusRaw == ready && $0.audioFileName != nil })
    }

    var body: some View {
        Group {
            if briefs.isEmpty {
                ADEmptyState(
                    systemImage: "waveform",
                    title: "No audio to delete",
                    message: "Audio shows up here once its transcript is ready."
                )
            } else {
                GroupedList {
                    Section {
                        ForEach(sorted) { brief in
                            ADListRow(
                                "\(brief.title)",
                                subtitle: "\(brief.createdAt.formatted(date: .abbreviated, time: .omitted)) · \(RecordingTime.text(brief.duration))",
                                accessory: .value("\(size(of: brief).fileSize)")
                            )
                            // Not a destructive role: that would remove the row before the user confirms.
                            .swipeActions(allowsFullSwipe: false) {
                                Button("Delete", systemImage: "trash") {
                                    pending = brief
                                    isConfirming = true
                                }
                                .tint(colors.destructive)
                            }
                        }
                    } footer: {
                        Text("Swipe to delete one. Transcripts stay in the Library, but audio cannot be brought back.")
                    }
                    Section {
                        DeleteButton(
                            title: "Delete all audio",
                            question: "Delete all audio?",
                            consequence: "Frees \(sorted.map(size).reduce(0, +).fileSize). Transcripts stay in the Library, but audio cannot be brought back.",
                            isDisabled: model.isDeleting
                        ) { Task { await model.deleteAudio(of: sorted) } }
                    }
                }
            }
        }
        .adBackground(\.groupedBackground)
        .navigationTitle("Audio")
        .alert("Delete this audio?", isPresented: $isConfirming, presenting: pending) { brief in
            Button("Delete audio", role: .destructive) { Task { await model.deleteAudio(of: [brief]) } }
            Button("Cancel", role: .cancel) {}
        } message: { brief in
            Text("Frees \(size(of: brief).fileSize). The transcript of “\(brief.title)” stays, but its audio cannot be brought back.")
        }
        .task { await model.measure() }
    }

    private var sorted: [Brief] {
        briefs.sorted { (size(of: $0), $0.createdAt) > (size(of: $1), $1.createdAt) }
    }

    private func size(of brief: Brief) -> Int64 {
        brief.audioFileName.flatMap { model.usage?.audioFiles[$0] } ?? 0
    }
}
