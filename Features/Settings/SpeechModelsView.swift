//
//  SpeechModelsView.swift
//  SmartBrief
//
//  Every speech model on this iPhone: what it is, whether it is used, and how to delete it.
//

import AtlasDesign
import SwiftUI

struct SpeechModelsView: View {
    @ObservedObject var model: StorageViewModel

    var body: some View {
        List {
            ForEach(model.models) { speechModel in
                section(for: speechModel)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Speech models")
        .disabled(model.isDeleting)
        .overlay { if model.isDeleting { ProgressView() } }
        .task { await model.measure() }
        .alert("Not everything was deleted", isPresented: $model.didFail) {} message: {
            Text("Try again in a moment.")
        }
    }

    private func section(for speechModel: SpeechModel) -> some View {
        let size = (model.usage?.modelSizes[speechModel.id] ?? 0).fileSize
        return Section {
            ADListRow(
                "\(speechModel.name)",
                subtitle: speechModel.statusTitle,
                systemImage: "text.bubble.fill",
                tileColor: speechModel.tileColor
            )
            ADListRow("Languages", accessory: .value(speechModel.isEnglishOnly ? "English" : "English, Vietnamese"))
            if speechModel.folder != nil {
                ADListRow("Size", accessory: .value("\(size)"))
            }
            if let date = speechModel.downloadedAt {
                ADListRow("Downloaded", accessory: .value("\(date.formatted(date: .abbreviated, time: .omitted))"))
            }
            // Under its label, because the full name is too long to fit beside it.
            ADListRow("Model ID", subtitle: "\(speechModel.id)")
            if speechModel.folder != nil {
                DeleteButton(
                    title: "Delete model",
                    question: "Delete \(speechModel.name)?",
                    consequence: speechModel.state == .unused
                        ? "Frees \(size). SmartBrief does not use this model."
                        : "Frees \(size). SmartBrief downloads it again before the next transcript.",
                    isDisabled: model.isModelInUse
                ) { Task { await model.deleteModel(speechModel) } }
            }
        } footer: {
            model.isModelInUse
                ? Text("Wait for the recording or transcript to finish before you delete a model.")
                : Text(speechModel.explanation)
        }
    }
}
