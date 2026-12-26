//
//  ChunkSummary+FoundationModels.swift
//  SmartBrief
//

import FoundationModels

nonisolated extension ChunkSummary: FoundationModelsSchemaProviding {
    static var foundationModelsSchema: GenerationSchema {
        GeneratedChunkSummary.generationSchema
    }
}
