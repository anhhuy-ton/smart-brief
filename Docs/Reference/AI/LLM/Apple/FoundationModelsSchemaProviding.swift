import FoundationModels

nonisolated protocol FoundationModelsSchemaProviding {
    static var foundationModelsSchema: GenerationSchema { get }
}
