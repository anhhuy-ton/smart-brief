import Foundation
import FoundationModels
import Testing
@testable import SmartBrief

struct GeneratedTwinDecodingTests {
    @Test func chunkSummaryTwinDecodes() throws {
        let twin = GeneratedChunkSummary(keyPoints: ["Plants use light"], keyTerms: ["Chlorophyll"])
        let decoded = try JSONDecoder().decode(ChunkSummary.self, from: Data(twin.generatedContent.jsonString.utf8))
        #expect(decoded == ChunkSummary(keyPoints: ["Plants use light"], keyTerms: ["Chlorophyll"]))
    }

    @Test func briefSummaryTwinDecodes() throws {
        let twin = GeneratedBriefSummary(title: "Photosynthesis", oneLineSummary: "How plants make energy.", keyPoints: ["Light becomes sugar"])
        let decoded = try JSONDecoder().decode(BriefSummary.self, from: Data(twin.generatedContent.jsonString.utf8))
        #expect(decoded.title == "Photosynthesis")
    }

    @Test func quizTwinDecodes() throws {
        let question = GeneratedQuizQuestion(prompt: "What do plants need?", options: ["Light", "Salt", "Sand", "Oil"], correctOptionIndex: 0, explanation: "Light drives photosynthesis.")
        let twin = GeneratedQuiz(questions: [question])
        let decoded = try JSONDecoder().decode(Quiz.self, from: Data(twin.generatedContent.jsonString.utf8))
        #expect(decoded.questions.first?.correctOptionIndex == 0)
    }
}
