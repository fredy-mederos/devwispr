//
//  FirebaseCrashReporter.swift
//  DevWispr
//

import Foundation
// import FirebaseCore
// import FirebaseCrashlytics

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

    init(
        adapter: CrashlyticsAdapting? = nil,
        isConfigured: @escaping () -> Bool = { false }
    ) {
        // Crashlytics is temporarily disabled while we investigate notarization delays.
    }

    func setCollectionEnabled(_ enabled: Bool) {}
    func log(_ message: String) {}
    func setCustomValue(_ value: Any?, forKey key: String) {}
    func record(error: Error, userInfo: [String: Any]) {}
}
