//
//  WrittenQuestion+FoundationModels.swift
//  SmartBrief
//

import FoundationModels

nonisolated extension WrittenQuestion: FoundationModelsSchemaProviding {
    static var foundationModelsSchema: GenerationSchema {
        GeneratedQuestion.generationSchema
    }
}
