//
//  AppLifecycleMonitorTests.swift
//  DevWisprTests
//

import Testing
@testable import DevWispr

private final class MockAutomaticTerminationController: AutomaticTerminationControlling {
    var reasons: [String] = []

    func disableAutomaticTermination(_ reason: String) {
        reasons.append(reason)
    }
}

@Suite("AppLifecycleMonitor")
struct AppLifecycleMonitorTests {

    @Test("launch disables automatic termination and records a launch event")
    @MainActor
    func launchDisablesAutomaticTermination() {
        let controller = MockAutomaticTerminationController()
        var recordedMessages: [String] = []
        let monitor = AppLifecycleMonitor(
            processInfo: controller,
            crashReporter: NoopCrashReporter(),
            sink: { recordedMessages.append($0) }
        )

        monitor.applicationDidFinishLaunching()

        #expect(controller.reasons == [AppLifecycleMonitor.automaticTerminationReason])
        #expect(recordedMessages == ["app_did_finish_launching automaticTerminationDisabled=true"])
    }

    @Test("record logs lifecycle events with their source details")
    @MainActor
    func recordLogsLifecycleEvents() {
        var recordedMessages: [String] = []
        let monitor = AppLifecycleMonitor(
            crashReporter: NoopCrashReporter(),
            sink: { recordedMessages.append($0) }
        )

        monitor.record(.didBecomeActive)
        monitor.record(.didResignActive)
        monitor.record(.popoverPresented)
        monitor.record(.popoverClosed)
        monitor.record(.quitRequested(source: "popover_footer"))
        monitor.record(.willTerminate)

        #expect(recordedMessages == [
            "app_did_become_active",
            "app_did_resign_active",
            "popover_presented",
            "popover_closed",
            "quit_requested source=popover_footer",
            "app_will_terminate",
        ])
    }
}
