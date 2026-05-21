//
//  FirebaseCrashReporter.swift
//  DevWispr
//

import Foundation
import FirebaseCore
import FirebaseCrashlytics

struct NoopCrashReporter: CrashReporting {
    func setCollectionEnabled(_ enabled: Bool) {}
    func log(_ message: String) {}
    func setCustomValue(_ value: Any?, forKey key: String) {}
    func record(error: Error, userInfo: [String: Any]) {}
}

protocol CrashlyticsAdapting {
    func setCollectionEnabled(_ enabled: Bool)
    func log(_ message: String)
    func setCustomValue(_ value: Any, forKey key: String)
    func record(error: Error, userInfo: [String: Any])
}

final class FirebaseCrashReporter: CrashReporting {
    static let shared = FirebaseCrashReporter()

    private let adapter: CrashlyticsAdapting
    private let isConfigured: () -> Bool

    init(
        adapter: CrashlyticsAdapting = FirebaseCrashlyticsAdapter(),
        isConfigured: @escaping () -> Bool = { FirebaseApp.app() != nil }
    ) {
        self.adapter = adapter
        self.isConfigured = isConfigured
    }

    func setCollectionEnabled(_ enabled: Bool) {
        guard isConfigured() else { return }
        adapter.setCollectionEnabled(enabled)
    }

    func log(_ message: String) {
        guard isConfigured() else { return }
        adapter.log(message)
    }

    func setCustomValue(_ value: Any?, forKey key: String) {
        guard isConfigured() else { return }
        adapter.setCustomValue(value ?? "<nil>", forKey: key)
    }

    func record(error: Error, userInfo: [String: Any]) {
        guard isConfigured() else { return }
        adapter.record(error: error, userInfo: userInfo)
    }
}

private final class FirebaseCrashlyticsAdapter: CrashlyticsAdapting {
    func setCollectionEnabled(_ enabled: Bool) {
        Crashlytics.crashlytics().setCrashlyticsCollectionEnabled(enabled)
    }

    func log(_ message: String) {
        Crashlytics.crashlytics().log(message)
    }

    func setCustomValue(_ value: Any, forKey key: String) {
        Crashlytics.crashlytics().setCustomValue(value, forKey: key)
    }

    func record(error: Error, userInfo: [String: Any]) {
        Crashlytics.crashlytics().record(error: error, userInfo: userInfo)
    }
}
