//
//  FirebaseCrashReporterTests.swift
//  DevWisprTests
//

import Foundation
import Testing
@testable import DevWispr

private final class MockCrashlyticsAdapter: CrashlyticsAdapting {
    var collectionEnabledValues: [Bool] = []
    var messages: [String] = []
    var customValues: [String: Any] = [:]
    var recordedErrors: [(error: Error, userInfo: [String: Any])] = []

    func setCollectionEnabled(_ enabled: Bool) {
        collectionEnabledValues.append(enabled)
    }

    func log(_ message: String) {
        messages.append(message)
    }

    func setCustomValue(_ value: Any, forKey key: String) {
        customValues[key] = value
    }

    func record(error: Error, userInfo: [String: Any]) {
        recordedErrors.append((error, userInfo))
    }
}

@Suite("FirebaseCrashReporter")
struct FirebaseCrashReporterTests {
    @Test("forwards values when Firebase is configured")
    func forwardsValuesWhenConfigured() {
        let adapter = MockCrashlyticsAdapter()
        let reporter = FirebaseCrashReporter(adapter: adapter, isConfigured: { true })
        let error = NSError(domain: "TestDomain", code: 7, userInfo: nil)

        reporter.setCollectionEnabled(true)
        reporter.log("hello")
        reporter.setCustomValue(42, forKey: "answer")
        reporter.setCustomValue(nil, forKey: "missing")
        reporter.record(error: error, userInfo: ["phase": "recording"])

        #expect(adapter.collectionEnabledValues == [true])
        #expect(adapter.messages == ["hello"])
        #expect((adapter.customValues["answer"] as? Int) == 42)
        #expect((adapter.customValues["missing"] as? String) == "<nil>")
        #expect(adapter.recordedErrors.count == 1)
        #expect((adapter.recordedErrors.first?.error as NSError?)?.domain == "TestDomain")
        #expect((adapter.recordedErrors.first?.userInfo["phase"] as? String) == "recording")
    }

    @Test("does nothing before Firebase is configured")
    func doesNothingWhenNotConfigured() {
        let adapter = MockCrashlyticsAdapter()
        let reporter = FirebaseCrashReporter(adapter: adapter, isConfigured: { false })

        reporter.setCollectionEnabled(true)
        reporter.log("hello")
        reporter.setCustomValue("value", forKey: "key")
        reporter.record(error: NSError(domain: "TestDomain", code: 1), userInfo: [:])

        #expect(adapter.collectionEnabledValues.isEmpty)
        #expect(adapter.messages.isEmpty)
        #expect(adapter.customValues.isEmpty)
        #expect(adapter.recordedErrors.isEmpty)
    }
}
