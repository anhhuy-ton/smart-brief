//
//  AppDependencies.swift
//  SmartBrief
//
//  Builds the services once. Coordinators pass each view model only
//  the services it needs.
//

import Foundation
import SwiftData

@MainActor
final class AppDependencies {
    let container: ModelContainer
    let transcriber: any SpeechTranscribing
    let importService: ImportService
    let recorder: RecordingController
    let storage: StorageService
    let space: RecordingSpace

    init(
        container: ModelContainer,
        extractor: AudioExtractor,
        transcriber: any SpeechTranscribing,
        recordings: RecordingStore,
        capture: any AudioCapturing,
        space: RecordingSpace,
        modelsDirectory: URL,
        cachesDirectory: URL
    ) {
        self.container = container
        self.transcriber = transcriber
        self.space = space
        storage = StorageService(
            audioDirectory: extractor.audioDirectory,
            recordingsDirectory: recordings.directory,
            modelsDirectory: modelsDirectory,
            cachesDirectory: cachesDirectory
        )
        importService = ImportService(extractor: extractor, transcriber: transcriber, context: container.mainContext)
        recorder = RecordingController(
            store: recordings,
            capture: capture,
            space: space,
            audioDirectory: extractor.audioDirectory,
            context: container.mainContext
        )
    }

    static func live() throws -> AppDependencies {
        let dependencies = AppDependencies(
            container: try ModelContainer(for: Brief.self, BriefSegment.self),
            extractor: AudioExtractor(audioDirectory: AudioExtractor.defaultAudioDirectory),
            transcriber: WhisperKitTranscriber(modelName: WhisperKitTranscriber.recommendedModelName),
            recordings: RecordingStore(directory: RecordingStore.defaultDirectory),
            capture: MicrophoneCapture(),
            space: .device,
            modelsDirectory: WhisperKitTranscriber.defaultModelsDirectory,
            cachesDirectory: .cachesDirectory
        )
        try dependencies.importService.failInterruptedImports()
        return dependencies
    }
}
