//
//  GeneratedBriefSummary.swift
//  SmartBrief
//
//  Created by Huy Ton on 6/12/26.
//

import FoundationModels

@Generable
nonisolated struct GeneratedBriefSummary {
    @Guide(description: "The topic of the lecture, at most 6 words")
    var title: String

    @Guide(description: "The main message of the lecture in one plain sentence, at most 20 words")
    var oneLineSummary: String

    @Guide(description: "The most important ideas of the lecture, in order, without repeats", .count(3...5))
    var keyPoints: [GeneratedSummaryPoint]
}
