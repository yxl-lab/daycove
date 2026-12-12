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
        var changes: [Bool] = []
        let monitor = PresenceMonitor { changes.append($0) }
        monitor.start()
        try await settle()
        try expect(changes, [false], "start in the available test session")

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
        try expect(changes, [false, true], "first clear sample is held")

        postApplication(NSApplication.didChangeScreenParametersNotification)
        try await settle()
        try expect(changes, [false, true, false], "second clear sample resumes")

        postApplication(.NSApplicationProtectedDataWillBecomeUnavailable)
        try await settle()
        try expect(changes, [false, true, false, true], "protected-data signal pauses")

        postWorkspace(NSWorkspace.screensDidSleepNotification)
        postApplication(.NSApplicationProtectedDataDidBecomeAvailable)
        try await settle()
        try expect(changes, [false, true, false, true], "screen sleep remains after data returns")

        postWorkspace(NSWorkspace.screensDidWakeNotification)
        try await settle()
        try expect(changes, [false, true, false, true], "screen wake is held for a clear sample")

        postApplication(NSApplication.didChangeScreenParametersNotification)
        try await settle()
        try expect(changes, [false, true, false, true, false], "screen wake resumes after second sample")

        monitor.stop()
        postWorkspace(NSWorkspace.willSleepNotification)
        try await settle()
        try expect(changes, [false, true, false, true, false], "stopped monitor ignores notifications")
        print("PresenceMonitor process-local checks passed")
    }
}
