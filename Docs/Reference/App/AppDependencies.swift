import Foundation

nonisolated struct AppDependencies: Sendable {
    let speech: any SpeechTranscribing
    let languageModel: any LanguageModelProviding

    var summarization: SummarizationService {
        SummarizationService(provider: languageModel, estimator: CharacterTokenEstimator())
    }

    static let live = AppDependencies(
        speech: WhisperKitTranscriber(modelName: WhisperKitTranscriber.recommendedModelName),
        languageModel: FoundationModelsProvider()
    )

    static let preview = AppDependencies(
        speech: FakeSpeechTranscriber(),
        languageModel: FakeLanguageModelProvider()
    )
}
