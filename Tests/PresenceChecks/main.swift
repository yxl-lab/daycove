import AppKit

private struct CheckFailure: Error, CustomStringConvertible {
    let description: String
}

@MainActor
private func settle() async throws {
    // PresenceMonitor moves notification handling onto the main actor.
    try await Task.sleep(nanoseconds: 75_000_000)
}

@MainActor
private func expect(_ actual: [Bool], _ expected: [Bool], _ step: String) throws {
    guard actual == expected else {
        throw CheckFailure(description: "\(step): expected \(expected), got \(actual)")
    }
    print("✓ \(step)")
}

@MainActor
private func postWorkspace(_ name: Notification.Name) {
    // This is only an in-process NotificationCenter post. It does not ask macOS
    // to sleep, wake, lock, or switch sessions.
    NSWorkspace.shared.notificationCenter.post(name: name, object: NSWorkspace.shared)
}

@MainActor
private func postApplication(_ name: Notification.Name) {
    NotificationCenter.default.post(name: name, object: NSApp)
}

@main
struct PresenceChecks {
    @MainActor
    static func main() async throws {
        _ = NSApplication.shared
        // Machine and clock sampling are replaced in this process, so the test
        // is deterministic even if CI is headless, locked, or heavily loaded.
        var simulatedSystemPause = false
        var simulatedNow = ContinuousClock().now
        var changes: [Bool] = []
        let monitor = PresenceMonitor(systemPaused: { simulatedSystemPause },
                                      monotonicNow: { simulatedNow }) { changes.append($0) }
        monitor.start()
        try await settle()
        try expect(changes, [false], "start in the simulated available session")

        postWorkspace(NSWorkspace.willSleepNotification)
        try await settle()
        try expect(changes, [false, true], "system sleep pauses")

        postWorkspace(NSWorkspace.sessionDidResignActiveNotification)
        try await settle()
        try expect(changes, [false, true], "second pause signal does not duplicate callback")

        postWorkspace(NSWorkspace.didWakeNotification)
        try await settle()
        try expect(changes, [false, true], "wake alone cannot clear inactive session")

        postWorkspace(NSWorkspace.sessionDidBecomeActiveNotification)
        try await settle()
        try expect(changes, [false, true], "clear state starts the stable interval")

        for _ in 0..<20 {
            postApplication(NSApplication.didChangeScreenParametersNotification)
        }
        try await settle()
        try expect(changes, [false, true], "rapid clear notifications cannot resume")
        simulatedNow = simulatedNow.advanced(by: .milliseconds(999))
        postApplication(NSApplication.didChangeScreenParametersNotification)
        try await settle()
        try expect(changes, [false, true], "less than one second clear remains paused")
        simulatedNow = simulatedNow.advanced(by: .milliseconds(1))
        postApplication(NSApplication.didChangeScreenParametersNotification)
        try await settle()
        try expect(changes, [false, true, false], "one stable second resumes")

        postApplication(.NSApplicationProtectedDataWillBecomeUnavailable)
        try await settle()
        try expect(changes, [false, true, false, true], "protected-data signal pauses")

        postWorkspace(NSWorkspace.screensDidSleepNotification)
        postApplication(.NSApplicationProtectedDataDidBecomeAvailable)
        try await settle()
        try expect(changes, [false, true, false, true], "screen sleep remains after data returns")

        postWorkspace(NSWorkspace.screensDidWakeNotification)
        try await settle()
        try expect(changes, [false, true, false, true], "screen wake starts a new stable interval")

        postApplication(NSApplication.didChangeScreenParametersNotification)
        try await settle()
        try expect(changes, [false, true, false, true], "second instant sample cannot resume")
        simulatedNow = simulatedNow.advanced(by: .seconds(1))
        postApplication(NSApplication.didChangeScreenParametersNotification)
        try await settle()
        try expect(changes, [false, true, false, true, false], "screen wake resumes after stable time")

        simulatedSystemPause = true
        postApplication(NSApplication.didChangeScreenParametersNotification)
        try await settle()
        try expect(changes, [false, true, false, true, false, true], "system probe pauses")
        simulatedSystemPause = false
        postApplication(NSApplication.didChangeScreenParametersNotification)
        try await settle()
        try expect(changes, [false, true, false, true, false, true], "probe clearing still waits")
        simulatedNow = simulatedNow.advanced(by: .milliseconds(900))
        postApplication(NSApplication.didChangeScreenParametersNotification)
        try await settle()
        try expect(changes, [false, true, false, true, false, true], "probe still paused before one second")
        simulatedSystemPause = true
        postApplication(NSApplication.didChangeScreenParametersNotification)
        try await settle()
        simulatedSystemPause = false
        postApplication(NSApplication.didChangeScreenParametersNotification)
        try await settle()
        simulatedNow = simulatedNow.advanced(by: .milliseconds(100))
        postApplication(NSApplication.didChangeScreenParametersNotification)
        try await settle()
        try expect(changes, [false, true, false, true, false, true], "new pause resets stable interval")
        simulatedNow = simulatedNow.advanced(by: .milliseconds(900))
        postApplication(NSApplication.didChangeScreenParametersNotification)
        try await settle()
        try expect(changes, [false, true, false, true, false, true, false], "probe resumes after stable time")

        monitor.stop()
        postWorkspace(NSWorkspace.willSleepNotification)
        try await settle()
        try expect(changes, [false, true, false, true, false, true, false], "stopped monitor ignores notifications")
        print("PresenceMonitor process-local checks passed")
    }
}
