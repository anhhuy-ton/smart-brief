import Foundation

nonisolated protocol TokenEstimating: Sendable {
    func estimatedTokens(in text: String) -> Int
}
