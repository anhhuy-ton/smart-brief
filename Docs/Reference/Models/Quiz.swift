import Foundation

nonisolated struct Quiz: StructuredOutput, Hashable {
    let questions: [QuizQuestion]
}
