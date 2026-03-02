//
//  MockUpdateChecker.swift
//  DevWisprTests
//

import Foundation
@testable import DevWispr

final class MockUpdateChecker: UpdateChecker {
    var shouldThrow: Error?
    var result: UpdateInfo?
    var checkCallCount = 0
    var lastUserInitiatedValue: Bool?
    var onCheck: (() -> Void)?

    func checkForUpdate(userInitiated: Bool) async throws -> UpdateInfo? {
        checkCallCount += 1
        lastUserInitiatedValue = userInitiated
        onCheck?()
        if let error = shouldThrow { throw error }
        return result
    }
}
