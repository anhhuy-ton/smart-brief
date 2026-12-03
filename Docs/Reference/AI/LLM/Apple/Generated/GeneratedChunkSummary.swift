import FoundationModels

@Generable
nonisolated struct GeneratedChunkSummary {
    @Guide(description: "The most important ideas in this part, each as one short sentence", .count(3...6))
    var keyPoints: [String]

    @Guide(description: "Terms, names or concepts a learner should remember", .maximumCount(5))
    var keyTerms: [String]
}
