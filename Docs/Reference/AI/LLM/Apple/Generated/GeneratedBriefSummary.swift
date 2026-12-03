import FoundationModels

@Generable
nonisolated struct GeneratedBriefSummary {
    @Guide(description: "A short, specific title, at most 8 words")
    var title: String

    @Guide(description: "One sentence that says what the whole content is about")
    var oneLineSummary: String

    @Guide(description: "The most important ideas of the whole content, in order", .count(5...8))
    var keyPoints: [String]
}
