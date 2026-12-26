//
//  GeneratedQuiz.swift
//  SmartBrief
//
//  Created by Huy Ton on 6/12/26.
//

import FoundationModels

@Generable
nonisolated struct GeneratedQuiz {
    @Guide(description: "Questions that test understanding, not trivia", .count(5))
    var questions: [GeneratedQuizQuestion]
}
