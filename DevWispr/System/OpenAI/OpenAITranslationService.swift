//
//  OpenAITranslationService.swift
//  DevWispr
//

import Foundation

final class OpenAITranslationService: TranslationService {
    private let client: OpenAIClient
    private let modelProvider: () -> String

    init(client: OpenAIClient, modelProvider: @escaping () -> String = { AppConfig.defaultTranslationModel }) {
        self.client = client
        self.modelProvider = modelProvider
    }

    func translate(text: String, to outputLanguage: Language) async throws -> TranslationResult {
        let prompt = "Translate the following text into \(outputLanguage.displayName). Return only the translated text.\n\nText:\n\(text)"
        let requestedModel = modelProvider().trimmingCharacters(in: .whitespacesAndNewlines)
        let model = requestedModel.isEmpty ? AppConfig.defaultTranslationModel : requestedModel
        let payload = ResponsesAPIRequest(model: model, input: prompt)

        let body = try JSONEncoder().encode(payload)
        let headers = ["Content-Type": "application/json"]
        let request = try client.makeRequest(
            path: "responses",
            method: "POST",
            headers: headers,
            body: body
        )

        let data = try await client.perform(request)
        let decoded = try JSONDecoder().decode(ResponsesAPIResponse.self, from: data)
        guard let outputText = decoded.extractedText else {
            throw OpenAIClient.ClientError.decodingFailed
        }

        return TranslationResult(text: outputText, outputLanguage: outputLanguage)
    }
}
