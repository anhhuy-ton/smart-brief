//
//  BriefSummary.swift
//  SmartBrief
//
//  Created by Huy Ton on 6/12/26.
//

import Foundation

nonisolated struct BriefSummary: StructuredOutput, Hashable {
    let title: String
    let oneLineSummary: String
    let keyPoints: [SummaryPoint]
}
