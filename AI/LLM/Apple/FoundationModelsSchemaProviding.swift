//
//  FoundationModelsSchemaProviding.swift
//  SmartBrief
//
//  Created by Huy Ton on 6/12/26.
//

import FoundationModels

nonisolated protocol FoundationModelsSchemaProviding {
    static var foundationModelsSchema: GenerationSchema { get }
}
