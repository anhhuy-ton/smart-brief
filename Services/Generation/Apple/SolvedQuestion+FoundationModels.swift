//
//  SolvedQuestion+FoundationModels.swift
//  SmartBrief
//

import FoundationModels

nonisolated extension SolvedQuestion: FoundationModelsSchemaProviding {
    static var foundationModelsSchema: GenerationSchema {
        GeneratedSolution.generationSchema
    }
}
