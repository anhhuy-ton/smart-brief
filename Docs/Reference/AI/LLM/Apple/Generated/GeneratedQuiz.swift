import FoundationModels

@Generable
nonisolated struct GeneratedQuiz {
    @Guide(description: "Questions that test understanding, not trivia", .count(5))
    var questions: [GeneratedQuizQuestion]
}
