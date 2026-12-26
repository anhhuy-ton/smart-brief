//
//  BriefSummary+FoundationModels.swift
//  SmartBrief
//

import FoundationModels

nonisolated extension BriefSummary: FoundationModelsSchemaProviding {
    static var foundationModelsSchema: GenerationSchema {
        GeneratedBriefSummary.generationSchema
    }
}
