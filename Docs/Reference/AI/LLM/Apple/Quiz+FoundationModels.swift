import FoundationModels

nonisolated extension Quiz: FoundationModelsSchemaProviding {
    static var foundationModelsSchema: GenerationSchema { GeneratedQuiz.generationSchema }
}
