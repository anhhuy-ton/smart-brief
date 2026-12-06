//
//  Quiz.swift
//  SmartBrief
//
//  Created by Huy Ton on 6/12/26.
//

import Foundation

nonisolated struct Quiz: StructuredOutput, Hashable {
    let questions: [QuizQuestion]
}
