//
//  StorageView.swift
//  SmartBrief
//

import AtlasDesign
import SwiftUI

struct StorageView: View {
    @ObservedObject var model: StorageViewModel
    let onShowAudio: () -> Void
    let onShowModels: () -> Void

    var body: some View {
        List {
            if let usage = model.usage {
                Section {
                    ADListRow("Used by SmartBrief", accessory: .value("\(usage.total.fileSize)"))
                        .listRowSeparator(usage.total > 0 ? .hidden : .automatic, edges: .bottom)
                    if usage.total > 0 {
                        StorageBar(usage: usage)
                            .listRowInsets(.top, 0)
                            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
                    }
                    if let free = model.freeBytes {
                        ADListRow("Free on this iPhone", accessory: .value("\(free.fileSize)"))
                    }
                }
                sections(for: usage)
            } else {
                HStack {
                    Spacer()
                    ProgressView()
                    Spacer()
                }
                .listRowBackground(Color.clear)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Storage")
        .disabled(model.isDeleting)
        .overlay { if model.isDeleting { ProgressView() } }
        .task { await model.measure() }
        .alert("Not everything was deleted", isPresented: $model.didFail) {} message: {
            Text("Try again in a moment.")
        }
    }

    @ViewBuilder
    private func sections(for usage: StorageUsage) -> some View {
        Section {
            ADListRow(
                "Audio",
                subtitle: "\(usage.audio.fileSize)",
                systemImage: "waveform",
                tileColor: .pink,
                accessory: .disclosure,
                action: onShowAudio
            )
            if usage.unfinishedRecordings > 0 {
                ADListRow(
                    "Unfinished recordings",
                    subtitle: "\(usage.unfinishedRecordings.fileSize)",
                    systemImage: "mic.fill",
                    tileColor: .pink
                )
            }
        } footer: {
            if usage.unfinishedRecordings > 0 {
                Text("Transcribe or discard unfinished recordings in the Library.")
            }
        }

        Section {
            ADListRow(
                "Speech models",
                subtitle: modelsSubtitle(usage.models),
                systemImage: "text.bubble.fill",
                tileColor: .blue,
                accessory: .disclosure,
                action: onShowModels
            )
        } footer: {
            Text("They turn speech into text on this iPhone.")
        }

        Section {
            ADListRow(
                "Temporary files",
                subtitle: "\(usage.temporary.fileSize)",
                systemImage: "clock.fill",
                tileColor: .orange
            )
            DeleteButton(
                title: "Clear temporary files",
                question: "Clear temporary files?",
                consequence: "Frees \(usage.temporary.fileSize). Nothing of yours is deleted. The next transcript takes longer to start.",
                isDisabled: usage.temporary == 0 || model.isModelInUse
            ) { Task { await model.clearTemporaryFiles() } }
        } footer: {
            footer("Files the speech model makes to start faster. Old ones can pile up.")
        }
    }

    private func modelsSubtitle(_ bytes: Int64) -> LocalizedStringKey {
        let downloaded = model.models.filter { $0.folder != nil }
        switch downloaded.count {
        case 0: return "Not downloaded"
        case 1: return "\(downloaded[0].name) · \(bytes.fileSize)"
        default: return "\(downloaded.count) models · \(bytes.fileSize)"
        }
    }

    private func footer(_ text: LocalizedStringKey) -> some View {
        model.isModelInUse ? Text("In use right now. Wait for the recording or transcript to finish.") : Text(text)
    }
}
