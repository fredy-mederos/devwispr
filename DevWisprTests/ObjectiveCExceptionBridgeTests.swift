//
//  ObjectiveCExceptionBridgeTests.swift
//  DevWisprTests
//

import Testing
@testable import DevWispr

@Suite("ObjectiveCExceptionBridge")
struct ObjectiveCExceptionBridgeTests {
    @Test("returns nil when no Objective-C exception is raised")
    func returnsNilForSuccessfulBlock() {
        let error = ObjectiveCExceptionBridge.catchException {}
        #expect(error == nil)
    }

    @Test("converts Objective-C exceptions into NSError values")
    func convertsExceptionsIntoNSError() {
        let error = ObjectiveCExceptionBridge.catchException {
            ObjectiveCExceptionThrower.raiseTestException()
        }

        #expect(error?.domain == ObjectiveCExceptionBridge.errorDomain)
        #expect(error?.userInfo[ObjectiveCExceptionBridge.exceptionNameKey] as? String == "DevWisprTestException")
        #expect(error?.userInfo[ObjectiveCExceptionBridge.exceptionReasonKey] as? String == "Simulated Objective-C exception")
    }
}
