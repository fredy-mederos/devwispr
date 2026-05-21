//
//  ObjectiveCExceptionBridge.swift
//  DevWispr
//

import Foundation

enum ObjectiveCExceptionBridge {
    static let errorDomain = "com.devwispr.objc-exception"
    static let exceptionNameKey = "ObjectiveCExceptionName"
    static let exceptionReasonKey = "ObjectiveCExceptionReason"

    static func catchException(_ block: () -> Void) -> NSError? {
        ObjectiveCExceptionCatcher.catchException(block) as NSError?
    }
}
