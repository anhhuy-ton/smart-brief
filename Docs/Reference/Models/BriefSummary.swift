import Foundation

nonisolated struct BriefSummary: StructuredOutput, Hashable {
    let title: String
    let oneLineSummary: String
    let keyPoints: [String]
}
