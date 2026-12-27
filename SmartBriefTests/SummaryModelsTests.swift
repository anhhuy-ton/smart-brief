//
//  SummaryModelsTests.swift
//  SmartBriefTests
//

import Foundation
import FoundationModels
import Testing
@testable import SmartBrief

private let modelIsAvailable = SystemLanguageModel.default.isAvailable

struct GeneratedCopyDecodingTests {
    @Test func chunkSummaryCopyDecodesIntoAppModel() throws {
        let copy = GeneratedChunkSummary(keyPoints: ["Plants use light"], keyTerms: ["Chlorophyll"])
        let decoded = try JSONDecoder().decode(ChunkSummary.self, from: Data(copy.generatedContent.jsonString.utf8))
        #expect(decoded == ChunkSummary(keyPoints: ["Plants use light"], keyTerms: ["Chlorophyll"]))
    }

    @Test func briefSummaryCopyDecodesIntoAppModel() throws {
        let copy = GeneratedBriefSummary(
            title: "Photosynthesis",
            oneLineSummary: "How plants make energy.",
            keyPoints: [GeneratedSummaryPoint(title: "Light becomes sugar", detail: "Chlorophyll does the work.")]
        )
        let decoded = try JSONDecoder().decode(BriefSummary.self, from: Data(copy.generatedContent.jsonString.utf8))
        #expect(decoded == BriefSummary(
            title: "Photosynthesis",
            oneLineSummary: "How plants make energy.",
            keyPoints: [SummaryPoint(title: "Light becomes sugar", detail: "Chlorophyll does the work.")]
        ))
    }

    @Test func schemasListTheAppModelFields() throws {
        let chunkSchema = try String(decoding: JSONEncoder().encode(ChunkSummary.foundationModelsSchema), as: UTF8.self)
        #expect(chunkSchema.contains("keyPoints"))
        #expect(chunkSchema.contains("keyTerms"))

        let briefSchema = try String(decoding: JSONEncoder().encode(BriefSummary.foundationModelsSchema), as: UTF8.self)
        #expect(briefSchema.contains("title"))
        #expect(briefSchema.contains("oneLineSummary"))
        #expect(briefSchema.contains("keyPoints"))
    }
}

struct SummaryGenerationTests {
    private let provider = FoundationModelsProvider()
    private let transcript = """
    Today we look at photosynthesis. Plants take in carbon dioxide through small openings in their leaves \
    called stomata. Their roots pull water from the soil. Inside the chloroplasts, chlorophyll absorbs \
    sunlight, and that energy turns water and carbon dioxide into glucose. Oxygen is released as a by-product, \
    which is the oxygen we breathe. Without photosynthesis, almost no life on Earth could exist.
    """

    @Test(.enabled(if: modelIsAvailable, "Needs Apple Intelligence on this device or Mac"))
    func generatesChunkSummary() async throws {
        let request = GenerationRequest(
            instructions: "You help a student review a lecture. Use only information from the transcript.",
            prompt: transcript,
            temperature: 0
        )
        let summary = try await provider.generate(request, as: ChunkSummary.self)
        print("[fm] key points: \(summary.keyPoints)")
        print("[fm] key terms: \(summary.keyTerms)")
        #expect((3...6).contains(summary.keyPoints.count))
        #expect(summary.keyTerms.count <= 5)
    }

    @Test(.enabled(if: modelIsAvailable, "Needs Apple Intelligence on this device or Mac"))
    func generatesBriefSummary() async throws {
        let request = GenerationRequest(
            instructions: "You summarize a lecture for a student.",
            prompt: transcript,
            temperature: 0
        )
        let summary = try await provider.generate(request, as: BriefSummary.self)
        print("[fm] \(summary.title) — \(summary.oneLineSummary)")
        #expect(!summary.title.isEmpty)
        #expect(!summary.oneLineSummary.isEmpty)
        #expect((3...5).contains(summary.keyPoints.count))
    }
}
