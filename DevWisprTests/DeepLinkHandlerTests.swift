//
//  DeepLinkHandlerTests.swift
//  DevWisprTests
//

import Foundation
import Testing
@testable import DevWispr

@Suite("DeepLinkHandler Tests")
struct DeepLinkHandlerTests {
    @MainActor
    private func makeAppState(settings: MockSettingsStore = MockSettingsStore()) -> AppState {
        AppState(container: AppContainer(settingsStore: settings))
    }

    @Test("Parses configure URL with translationModel")
    func parsesConfigureURLWithTranslationModel() {
        let url = URL(string: "devwispr://configure?translationModel=gpt-4.1-mini")!

        let request = DeepLinkHandler.configurationRequest(from: url)

        #expect(request == DeepLinkHandler.ConfigurationRequest(
            baseURL: nil,
            apiKeyURL: nil,
            transcriptionModel: nil,
            translationModel: "gpt-4.1-mini"
        ))
    }

    @Test("Model-only deeplink preserves provider and custom URLs")
    @MainActor
    func modelOnlyDeeplinkPreservesProviderAndURLs() {
        let settings = MockSettingsStore()
        settings.apiProvider = .custom
        settings.customBaseURL = "https://proxy.example.com/v1"
        settings.customApiKeyURL = "https://proxy.example.com/keys"
        let appState = makeAppState(settings: settings)
        let request = DeepLinkHandler.ConfigurationRequest(
            baseURL: nil,
            apiKeyURL: nil,
            transcriptionModel: nil,
            translationModel: "gpt-4.1-mini"
        )

        DeepLinkHandler.apply(request, to: appState)

        #expect(appState.apiProvider == .custom)
        #expect(appState.customBaseURL == "https://proxy.example.com/v1")
        #expect(appState.customApiKeyURL == "https://proxy.example.com/keys")
        #expect(appState.translationModel == "gpt-4.1-mini")
    }

    @Test("Full deeplink with baseURL and translationModel updates both")
    @MainActor
    func fullDeeplinkUpdatesBaseURLAndTranslationModel() {
        let settings = MockSettingsStore()
        settings.apiProvider = .openAI
        let appState = makeAppState(settings: settings)
        let request = DeepLinkHandler.ConfigurationRequest(
            baseURL: "https://proxy.example.com/v1",
            apiKeyURL: "https://proxy.example.com/keys",
            transcriptionModel: nil,
            translationModel: "gpt-4.1-mini"
        )

        DeepLinkHandler.apply(request, to: appState)

        #expect(appState.apiProvider == .custom)
        #expect(appState.customBaseURL == "https://proxy.example.com/v1")
        #expect(appState.customApiKeyURL == "https://proxy.example.com/keys")
        #expect(appState.translationModel == "gpt-4.1-mini")
    }

    @Test("Parses configure URL with transcriptionModel")
    func parsesConfigureURLWithTranscriptionModel() {
        let url = URL(string: "devwispr://configure?transcriptionModel=whisper-1")!

        let request = DeepLinkHandler.configurationRequest(from: url)

        #expect(request == DeepLinkHandler.ConfigurationRequest(
            baseURL: nil,
            apiKeyURL: nil,
            transcriptionModel: "whisper-1",
            translationModel: nil
        ))
    }

    @Test("Parses configure URL with every parameter")
    func parsesConfigureURLWithEveryParameter() {
        let url = URL(string: "devwispr://configure?baseURL=https://proxy.example.com/v1&apiKeyURL=https://proxy.example.com/keys&transcriptionModel=%20stt-model%20&translationModel=text-model")!

        let request = DeepLinkHandler.configurationRequest(from: url)

        #expect(request == DeepLinkHandler.ConfigurationRequest(
            baseURL: "https://proxy.example.com/v1",
            apiKeyURL: "https://proxy.example.com/keys",
            transcriptionModel: "stt-model",
            translationModel: "text-model"
        ))
    }

    @Test("Transcription-model deeplink updates only the transcription model")
    @MainActor
    func transcriptionModelDeeplinkUpdatesOnlyTranscriptionModel() {
        let settings = MockSettingsStore()
        settings.apiProvider = .custom
        settings.customBaseURL = "https://proxy.example.com/v1"
        settings.translationModel = "text-model"
        let appState = makeAppState(settings: settings)
        let request = DeepLinkHandler.ConfigurationRequest(
            baseURL: nil,
            apiKeyURL: nil,
            transcriptionModel: "whisper-1",
            translationModel: nil
        )

        DeepLinkHandler.apply(request, to: appState)

        #expect(appState.transcriptionModel == "whisper-1")
        #expect(settings.transcriptionModel == "whisper-1")
        #expect(appState.translationModel == "text-model")
        #expect(appState.apiProvider == .custom)
        #expect(appState.customBaseURL == "https://proxy.example.com/v1")
    }

    @Test("Confirmation message lists both models")
    func confirmationMessageListsBothModels() {
        let request = DeepLinkHandler.ConfigurationRequest(
            baseURL: nil,
            apiKeyURL: nil,
            transcriptionModel: "stt-model",
            translationModel: "text-model"
        )

        let message = DeepLinkHandler.confirmationMessage(for: request)

        #expect(message.contains("stt-model"))
        #expect(message.contains("text-model"))
    }

    @Test("Models default to app config and reset clears the stored override")
    @MainActor
    func modelsDefaultToAppConfigAndResetClearsOverride() {
        let settings = MockSettingsStore()
        let appState = makeAppState(settings: settings)

        #expect(appState.transcriptionModel == AppConfig.defaultTranscriptionModel)
        #expect(appState.translationModel == AppConfig.defaultTranslationModel)
        #expect(appState.isTranscriptionModelCustom == false)
        #expect(appState.isTranslationModelCustom == false)

        appState.updateTranscriptionModel("stt-model")
        appState.updateTranslationModel("text-model")

        #expect(appState.isTranscriptionModelCustom)
        #expect(appState.isTranslationModelCustom)

        appState.resetTranscriptionModel()
        appState.resetTranslationModel()

        #expect(appState.transcriptionModel == AppConfig.defaultTranscriptionModel)
        #expect(appState.translationModel == AppConfig.defaultTranslationModel)
        #expect(settings.transcriptionModel == nil)
        #expect(settings.translationModel == nil)
    }

    @Test("Ignores configure URL with no supported parameters")
    func ignoresConfigureURLWithNoSupportedParameters() {
        let url = URL(string: "devwispr://configure?apiKeyURL=https://proxy.example.com/keys")!

        let request = DeepLinkHandler.configurationRequest(from: url)

        #expect(request == nil)
    }
}
