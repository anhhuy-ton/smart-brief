import FoundationModels

nonisolated extension ChunkSummary: FoundationModelsSchemaProviding {
    static var foundationModelsSchema: GenerationSchema { GeneratedChunkSummary.generationSchema }
}
