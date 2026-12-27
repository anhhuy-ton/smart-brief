//
//  KeyPointLocator.swift
//  SmartBrief
//
//  Finds where in the lecture a key point was said, by the words they share.
//  Rare words count more than common ones.
//

import Foundation

nonisolated struct KeyPointLocator {
    /// About as long as a lecturer spends on one point.
    static let spokenPassage: TimeInterval = 45
    /// Share of the point's words, by weight, a passage needs to count as a match.
    private static let minimumMatch = 0.35

    private let passageLength: TimeInterval
    private let segments: [TranscriptSegment]
    private let wordsBySegment: [Set<String>]
    private let weights: [String: Double]

    init(segments: [TranscriptSegment], passageLength: TimeInterval = spokenPassage) {
        self.passageLength = passageLength
        self.segments = segments.sorted { $0.start < $1.start }
        wordsBySegment = self.segments.map { Self.words(in: $0.text) }
        let counts = wordsBySegment.joined().reduce(into: [String: Int]()) { $0[$1, default: 0] += 1 }
        let total = Double(wordsBySegment.count)
        weights = counts.mapValues { log(1 + total / Double($0)) }
    }

    func start(of point: String) -> TimeInterval? {
        let words = Self.words(in: point)
        let heaviest = weights.values.max() ?? 0
        // Words the lecture never uses count against the match.
        let possible = words.reduce(0) { $0 + (weights[$1] ?? heaviest) }
        guard possible > 0 else { return nil }

        var best: (index: Int, score: Double)?
        for index in segments.indices where !words.isDisjoint(with: wordsBySegment[index]) {
            let score = passage(from: index).intersection(words).reduce(0) { $0 + (weights[$1] ?? 0) }
            // On a tie the later start is closer to the words themselves.
            if score >= best?.score ?? 0 {
                best = (index, score)
            }
        }
        guard let best, best.score / possible >= Self.minimumMatch else { return nil }
        return segments[best.index].start
    }

    private func passage(from index: Int) -> Set<String> {
        let end = segments[index].start + passageLength
        return segments.indices[index...]
            .prefix { $0 == index || segments[$0].start < end }
            .reduce(into: []) { $0.formUnion(wordsBySegment[$1]) }
    }

    private static func words(in text: String) -> Set<String> {
        Set(text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init))
    }
}
