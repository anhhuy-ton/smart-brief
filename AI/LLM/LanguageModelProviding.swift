//
//  LanguageModelProviding.swift
//  SmartBrief
//
//  Created by Huy Ton on 6/12/26.
//

import Foundation

nonisolated protocol LanguageModelProviding: Sendable {
    var capabilities: ModelCapabilities { get }
    
    func availability(for locale: Locale) async -> ProviderAvailability
    
    func streamText(_ request: GenerationRequest) -> AsyncThrowingStream<String, Error>
    
    func generate<Output: StructuredOutput>(_ request: GenerationRequest, as type: Output.Type) async throws -> Output
}
