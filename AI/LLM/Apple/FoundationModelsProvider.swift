//
//  FoundationModelsProvider.swift
//  SmartBrief
//
//  Created by Huy Ton on 6/12/26.
//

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
            return model.supportsLocale(locale) ? .available : .unavailable(reason: .unsupportedLocale)
        case .unavailable(.appleIntelligenceNotEnabled):
            return .unavailable(reason: .disabledByUser)
        case .unavailable(.modelNotReady):
            return .unavailable(reason: .modelNotReady)
        case .unavailable:
            return .unavailable(reason: .unsupportedDevice)
        }
    }
    
    func streamText(_ request: GenerationRequest) -> AsyncThrowingStream<String, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                let session = LanguageModelSession(model: model, instructions: request.instructions)
                do {
                    for try await snapshot in session.streamResponse(to: request.prompt, options: options(for: request)) {
                        continuation.yield(snapshot.content)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: Self.aiError(from: error))
                }
            }
            continuation.onTermination = { _ in task.cancel() }
            
        }
    }
    
    func generate<Output>(_ request: GenerationRequest, as type: Output.Type) async throws -> Output where Output : StructuredOutput {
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
            throw Self.aiError(from: error)
        }
        do {
            return try JSONDecoder().decode(Output.self, from: Data(response.content.jsonString.utf8))
        } catch {
            throw AIError.invalidOutput
        }
    }
    
    static func aiError(from error: Error) -> AIError {
        if let aiError = error as? AIError {
            return aiError
        }
        if #available(iOS 27.0, macOS 27.0, *), let aiError = currentError(from: error) {
            return aiError
        }
        // iOS 26 reports everything as a GenerationError.
        guard let generationError = error as? LanguageModelSession.GenerationError else {
            return .engineFailure(message: error.localizedDescription)
        }
        switch generationError {
        case .exceededContextWindowSize:
            return .contextWindowExceeded
        case .guardrailViolation, .refusal:
            return .contentBlocked
        case .unsupportedLanguageOrLocale:
            return .unsupportedLocale
        case .decodingFailure:
            return .invalidOutput
        case .assetsUnavailable:
            return .unavailable(reason: .modelNotReady)
        default:
            return .engineFailure(message: generationError.localizedDescription)
        }
    }
    
    /// iOS 27 replaced GenerationError with several smaller error types.
    @available(iOS 27.0, macOS 27.0, *)
    private static func currentError(from error: Error) -> AIError? {
        switch error {
        case LanguageModelError.contextSizeExceeded:
            return .contextWindowExceeded
        case LanguageModelError.guardrailViolation, LanguageModelError.refusal:
            return .contentBlocked
        case LanguageModelError.unsupportedLanguageOrLocale:
            return .unsupportedLocale
        case SystemLanguageModel.Error.assetsUnavailable:
            return .unavailable(reason: .modelNotReady)
        case is GeneratedContent.ParsingError:
            return .invalidOutput
        default:
            return nil
        }
    }
    
    private func options(for request: GenerationRequest) -> GenerationOptions {
        GenerationOptions(temperature: request.temperature, maximumResponseTokens: request.maximumResponseTokens)
    }
}
