//
//  FirebaseCrashReporterTests.swift
//  DevWisprTests
//

import Foundation
import Testing
@testable import DevWispr

@Suite("FirebaseCrashReporter")
struct FirebaseCrashReporterTests {
    @Test("is currently a no-op while Crashlytics integration is disabled")
    func isCurrentlyNoop() {
        let reporter = FirebaseCrashReporter()

        reporter.setCollectionEnabled(true)
        reporter.log("hello")
        reporter.setCustomValue(42, forKey: "answer")
        reporter.setCustomValue(nil, forKey: "missing")
        reporter.record(error: NSError(domain: "TestDomain", code: 7), userInfo: ["phase": "recording"])
    }
}
