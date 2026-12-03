import Foundation

nonisolated struct FakeLanguageModelProvider: LanguageModelProviding {
    var capabilities = ModelCapabilities(contextWindowTokens: 4096, isOnDevice: true)
    var outputs: [String: any StructuredOutput] = [
        String(describing: ChunkSummary.self): ChunkSummary(keyPoints: ["Plants use light"], keyTerms: ["Photosynthesis"]),
        String(describing: BriefSummary.self): BriefSummary(title: "Photosynthesis", oneLineSummary: "How plants make energy.", keyPoints: ["Plants use light"]),
    ]

    func availability(for locale: Locale) async -> ProviderAvailability { .available }

    func streamText(_ request: GenerationRequest) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            continuation.yield("Plants")
            continuation.yield("Plants use light.")
            continuation.finish()
        }
    }

    func generate<Output: StructuredOutput>(_ request: GenerationRequest, as type: Output.Type) async throws -> Output {
        guard let output = outputs[String(describing: Output.self)] as? Output else {
            throw AIError.unsupportedOutputType
        }
        return output
    }
}
