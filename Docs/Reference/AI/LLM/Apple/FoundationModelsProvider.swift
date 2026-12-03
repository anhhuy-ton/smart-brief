import Foundation
import FoundationModels

nonisolated struct FoundationModelsProvider: LanguageModelProviding {
    private let model: SystemLanguageModel

    init(model: SystemLanguageModel = .default) {
        self.model = model
    }

    var capabilities: ModelCapabilities {
        ModelCapabilities(contextWindowTokens: model.contextSize, isOnDevice: true)
    }

    func availability(for locale: Locale) async -> ProviderAvailability {
        switch model.availability {
        case .available:
            return model.supportsLocale(locale) ? .available : .unavailable(.unsupportedLocale)
        case .unavailable(.appleIntelligenceNotEnabled):
            return .unavailable(.disabledByUser)
        case .unavailable(.modelNotReady):
            return .unavailable(.modelNotReady)
        case .unavailable:
            return .unavailable(.unsupportedDevice)
        }
    }

    func streamText(_ request: GenerationRequest) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                let session = LanguageModelSession(model: model, instructions: request.instructions)
                do {
                    for try await snapshot in session.streamResponse(to: request.prompt, options: options(for: request)) {
                        continuation.yield(snapshot.content)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: Self.mapError(error))
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func generate<Output: StructuredOutput>(_ request: GenerationRequest, as type: Output.Type) async throws -> Output {
        guard let schemaType = Output.self as? any FoundationModelsSchemaProviding.Type else {
            throw AIError.unsupportedOutputType
        }
        let session = LanguageModelSession(model: model, instructions: request.instructions)
        let response: LanguageModelSession.Response<GeneratedContent>
        do {
            response = try await session.respond(
                to: request.prompt,
                schema: schemaType.foundationModelsSchema,
                options: options(for: request)
            )
        } catch {
            throw Self.mapError(error)
        }
        do {
            return try JSONDecoder().decode(Output.self, from: Data(response.content.jsonString.utf8))
        } catch {
            throw AIError.invalidOutput
        }
    }

    private func options(for request: GenerationRequest) -> GenerationOptions {
        GenerationOptions(temperature: request.temperature, maximumResponseTokens: request.maximumResponseTokens)
    }

    private static func mapError(_ error: Error) -> Error {
        guard let generationError = error as? LanguageModelSession.GenerationError else { return error }
        switch generationError {
        case .exceededContextWindowSize:
            return AIError.contextWindowExceeded
        case .guardrailViolation, .refusal:
            return AIError.contentBlocked
        case .unsupportedLanguageOrLocale:
            return AIError.unsupportedLocale
        case .decodingFailure:
            return AIError.invalidOutput
        case .assetsUnavailable:
            return AIError.unavailable(.modelNotReady)
        default:
            return AIError.engineFailure(generationError.localizedDescription)
        }
    }
}
