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
            translationModel: "gpt-4.1-mini"
        )

        DeepLinkHandler.apply(request, to: appState)

        #expect(appState.apiProvider == .custom)
        #expect(appState.customBaseURL == "https://proxy.example.com/v1")
        #expect(appState.customApiKeyURL == "https://proxy.example.com/keys")
        #expect(appState.translationModel == "gpt-4.1-mini")
    }

    @Test("Ignores configure URL with no supported parameters")
    func ignoresConfigureURLWithNoSupportedParameters() {
        let url = URL(string: "devwispr://configure?apiKeyURL=https://proxy.example.com/keys")!

        let request = DeepLinkHandler.configurationRequest(from: url)

        #expect(request == nil)
    }
}
