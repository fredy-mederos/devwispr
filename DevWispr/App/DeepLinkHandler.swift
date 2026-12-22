//
//  DeepLinkHandler.swift
//  DevWispr
//

import AppKit
import Foundation

struct DeepLinkHandler {
    struct ConfigurationRequest: Equatable {
        let baseURL: String?
        let apiKeyURL: String?
        let transcriptionModel: String?
        let translationModel: String?

        var hasChanges: Bool {
            baseURL != nil || transcriptionModel != nil || translationModel != nil
        }
    }

    @MainActor
    static func handle(_ url: URL, appState: AppState) {
        guard let request = configurationRequest(from: url) else { return }
        showConfirmation(for: request, appState: appState)
    }

    @MainActor
    static func apply(_ request: ConfigurationRequest, to appState: AppState) {
        if let baseURL = request.baseURL {
            appState.apiProvider = .custom
            appState.customBaseURL = baseURL
            if let apiKeyURL = request.apiKeyURL {
                appState.customApiKeyURL = apiKeyURL
            }
        }

        if let transcriptionModel = request.transcriptionModel {
            appState.updateTranscriptionModel(transcriptionModel)
        }

        if let translationModel = request.translationModel {
            appState.updateTranslationModel(translationModel)
        }
    }

    static func configurationRequest(from url: URL) -> ConfigurationRequest? {
        guard url.scheme == "devwispr", url.host == "configure" else { return nil }
        let params = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        let baseURL = normalizedQueryValue(named: "baseURL", in: params)
        let transcriptionModel = normalizedQueryValue(named: "transcriptionModel", in: params)
        let translationModel = normalizedQueryValue(named: "translationModel", in: params)
        let apiKeyURL = baseURL == nil ? nil : normalizedQueryValue(named: "apiKeyURL", in: params)

        let request = ConfigurationRequest(
            baseURL: baseURL,
            apiKeyURL: apiKeyURL,
            transcriptionModel: transcriptionModel,
            translationModel: translationModel
        )

        return request.hasChanges ? request : nil
    }

    static func confirmationMessage(for request: ConfigurationRequest) -> String {
        var sections = [String(localized: "DevWispr received a configuration request.")]

        if let baseURL = request.baseURL {
            sections.append(String(localized: "Set API base URL to:\n\(baseURL)"))
        }

        if let apiKeyURL = request.apiKeyURL {
            sections.append(String(localized: "API key URL:\n\(apiKeyURL)"))
        }

        if let transcriptionModel = request.transcriptionModel {
            sections.append(String(localized: "Set transcription model to:\n\(transcriptionModel)"))
        }

        if let translationModel = request.translationModel {
            sections.append(String(localized: "Set translation model to:\n\(translationModel)"))
        }

        return sections.joined(separator: "\n\n")
    }

    @MainActor
    private static func showConfirmation(for request: ConfigurationRequest, appState: AppState) {
        let alert = NSAlert()
        alert.messageText = String(localized: "Configure DevWispr")
        alert.informativeText = confirmationMessage(for: request)
        alert.alertStyle = .informational
        alert.addButton(withTitle: String(localized: "Apply"))
        alert.addButton(withTitle: String(localized: "Cancel"))

        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()

        if response == .alertFirstButtonReturn {
            apply(request, to: appState)
        }
    }

    private static func normalizedQueryValue(named name: String, in params: [URLQueryItem]?) -> String? {
        guard let rawValue = params?.first(where: { $0.name == name })?.value else {
            return nil
        }
        let value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
}
