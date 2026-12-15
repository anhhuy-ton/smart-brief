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

    init(container: ModelContainer, extractor: AudioExtractor, transcriber: any SpeechTranscribing) {
        self.container = container
        self.transcriber = transcriber
        importService = ImportService(extractor: extractor, transcriber: transcriber, context: container.mainContext)
    }

    static func live() throws -> AppDependencies {
        AppDependencies(
            container: try ModelContainer(for: Brief.self, BriefSegment.self),
            extractor: AudioExtractor(audioDirectory: AudioExtractor.defaultAudioDirectory),
            transcriber: WhisperKitTranscriber(modelName: WhisperKitTranscriber.recommendedModelName)
        )
    }
}
