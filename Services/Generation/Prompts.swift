//
//  Prompts.swift
//  SmartBrief
//
//  Created by Huy Ton on 6/12/26.
//

import Foundation

nonisolated enum Prompts {
    static func chunkSummary(_ chunk: TranscriptChunk, locale: Locale) -> GenerationRequest {
        GenerationRequest(
            instructions: """
            You help a student review a lecture. You read one part of a transcript and pull out what matters.
            Use only information from the transcript. \(languageRule(for: locale))
            """,
            prompt: "Transcript part \(chunk.index + 1):\n\(chunk.text)",
            temperature: 0.3
        )
    }

    static func finalSummary(_ parts: [ChunkSummary], locale: Locale) -> GenerationRequest {
        let notes = parts.enumerated().map { offset, part in
            "Part \(offset + 1):\n" + part.keyPoints.map { "- \($0)" }.joined(separator: "\n")
        }
        return GenerationRequest(
            instructions: """
            You combine notes from consecutive parts of one lecture into a single summary for a student.
            Merge repeated ideas. Keep the original order. \(languageRule(for: locale))
            """,
            prompt: notes.joined(separator: "\n\n"),
            temperature: 0.3
        )
    }

    private static func languageRule(for locale: Locale) -> String {
        locale.language.languageCode == .vietnamese ? "Write in Vietnamese." : "Write in English."
    }
}
