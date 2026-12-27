//
//  Prompts.swift
//  SmartBrief
//
//  Created by Huy Ton on 6/12/26.
//

import Foundation

nonisolated enum Prompts {
    /// Without a limit the model sometimes repeats itself until its memory is full, which takes minutes.
    private static let responseLimit = 800

    static func chunkSummary(_ chunk: TranscriptChunk, locale: Locale) -> GenerationRequest {
        GenerationRequest(
            instructions: """
            You help a student review a lecture. You read one part of its transcript and note what the lecturer teaches: \
            ideas, definitions, causes and results.
            Leave out anything that is not the subject itself: greetings, enrollment, homework, exams, textbooks, \
            and requests to subscribe.
            Use only information from the transcript. \(languageRule(for: locale))
            """,
            prompt: "Transcript part \(chunk.index + 1):\n\(chunk.text)",
            temperature: 0.3,
            maximumResponseTokens: responseLimit
        )
    }

    static func finalSummary(_ parts: [ChunkSummary], locale: Locale) -> GenerationRequest {
        let notes = parts.enumerated().map { offset, part in
            "Part \(offset + 1):\n" + part.keyPoints.map { "- \($0)" }.joined(separator: "\n")
        }
        return GenerationRequest(
            instructions: """
            You turn notes from one lecture into a summary a student can read in one minute.
            Choose the few ideas that matter most across all parts, merge repeated ones, and keep the original order.
            Write about the subject, not about the lecture: never "this lecture covers" or "the speaker explains".
            Leave out enrollment, homework, exams and textbooks.
            Use only information from the notes. \(languageRule(for: locale))
            """,
            prompt: notes.joined(separator: "\n\n"),
            temperature: 0.3,
            maximumResponseTokens: responseLimit
        )
    }

    /// Earlier questions are not listed here: the small model copies them instead of avoiding them.
    static func question(about text: String, temperature: Double, locale: Locale) -> GenerationRequest {
        GenerationRequest(
            instructions: """
            You write one multiple-choice question that checks whether a student understood a lecture.
            Ask about the subject itself: an idea, a definition, a cause or a result. \
            Never ask about the lecturer, the course, homework or exams. \
            The student does not see the text, so never mention a text, passage or transcript.
            Exactly one answer may be right. Each wrong answer must contradict the lecture, \
            not be another example or another name of the right one. \
            Use only information from the transcript. \(languageRule(for: locale))
            """,
            prompt: "Transcript:\n\(text)",
            temperature: temperature,
            maximumResponseTokens: responseLimit
        )
    }

    static func solution(to question: QuizQuestion, using text: String) -> GenerationRequest {
        let options = question.options.enumerated().map { "\($0 + 1). \($1)" }.joined(separator: "\n")
        return GenerationRequest(
            instructions: "You answer a multiple-choice question using only the transcript of a lecture. List every option that is right.",
            prompt: "Transcript:\n\(text)\n\nQuestion: \(question.prompt)\n\(options)",
            temperature: 0,
            maximumResponseTokens: 100
        )
    }

    private static func languageRule(for locale: Locale) -> String {
        locale.language.languageCode == .vietnamese ? "Write in Vietnamese." : "Write in English."
    }
}
