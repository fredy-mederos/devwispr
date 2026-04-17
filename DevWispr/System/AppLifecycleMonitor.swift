//
//  AppLifecycleMonitor.swift
//  DevWispr
//

import Foundation
import OSLog

protocol AutomaticTerminationControlling: AnyObject {
    func disableAutomaticTermination(_ reason: String)
}

extension ProcessInfo: AutomaticTerminationControlling {}

enum AppLifecycleEvent: Equatable {
    case didBecomeActive
    case didResignActive
    case willTerminate
    case popoverPresented
    case popoverClosed
    case quitRequested(source: String)

    var message: String {
        switch self {
        case .didBecomeActive:
            return "app_did_become_active"
        case .didResignActive:
            return "app_did_resign_active"
        case .willTerminate:
            return "app_will_terminate"
        case .popoverPresented:
            return "popover_presented"
        case .popoverClosed:
            return "popover_closed"
        case let .quitRequested(source):
            return "quit_requested source=\(source)"
        }
    }
}

@MainActor
final class AppLifecycleMonitor {
    static let automaticTerminationReason =
        "DevWispr is a resident menu bar app and should remain running without open windows."
    static let shared = AppLifecycleMonitor()

    private let processInfo: AutomaticTerminationControlling
    private let logger: Logger
    private let sink: (String) -> Void

    init(
        processInfo: AutomaticTerminationControlling = ProcessInfo.processInfo,
        sink: ((String) -> Void)? = nil
    ) {
        self.processInfo = processInfo
        self.logger = Logger(
            subsystem: Bundle.main.bundleIdentifier ?? "com.devwispr.app",
            category: "Lifecycle"
        )
        self.sink = sink ?? { [logger = self.logger] message in
            logger.notice("\(message, privacy: .public)")
        }
    }

    func applicationDidFinishLaunching() {
        processInfo.disableAutomaticTermination(Self.automaticTerminationReason)
        sink("app_did_finish_launching automaticTerminationDisabled=true")
    }

    func record(_ event: AppLifecycleEvent) {
        sink(event.message)
    }
}
