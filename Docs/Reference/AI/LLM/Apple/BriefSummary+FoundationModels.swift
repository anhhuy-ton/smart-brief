import FoundationModels

nonisolated extension BriefSummary: FoundationModelsSchemaProviding {
    static var foundationModelsSchema: GenerationSchema { GeneratedBriefSummary.generationSchema }
}
