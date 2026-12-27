//
//  SoftwareLicense.swift
//  SmartBrief
//
//  Work by others inside the app. The full texts are in Resources/Licenses.
//  Add a case here when the app gets a new package or model.
//

import Foundation

enum SoftwareLicense: String, CaseIterable, Identifiable {
    case whisperKit = "WhisperKit"
    case whisper = "Whisper"
    case swiftTransformers = "SwiftTransformers"

    var id: Self { self }

    var name: String {
        switch self {
        case .whisperKit: "WhisperKit"
        case .whisper: "Whisper"
        case .swiftTransformers: "swift-transformers"
        }
    }

    var owner: String {
        switch self {
        case .whisperKit: "Argmax"
        case .whisper: "OpenAI"
        case .swiftTransformers: "Hugging Face"
        }
    }

    var kind: String {
        switch self {
        case .whisperKit, .whisper: "MIT"
        case .swiftTransformers: "Apache 2.0"
        }
    }

    var purpose: String {
        switch self {
        case .whisperKit: String(localized: "Runs the speech model on this iPhone.")
        case .whisper: String(localized: "The speech model that turns audio into text.")
        case .swiftTransformers: String(localized: "Prepares text for the speech model. Included in WhisperKit, with changes by Argmax.")
        }
    }

    var website: URL? {
        switch self {
        case .whisperKit: URL(string: "https://github.com/argmaxinc/argmax-oss-swift")
        case .whisper: URL(string: "https://github.com/openai/whisper")
        case .swiftTransformers: URL(string: "https://github.com/huggingface/swift-transformers")
        }
    }

    var text: String? {
        Bundle.main.url(forResource: "License-\(rawValue)", withExtension: "txt")
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
    }
}
