import AppKit
import CoreGraphics

/// Reports whether reminders should stop while the user cannot see the desktop.
///
/// macOS does not publish an exact lock-state API for ordinary apps. This monitor
/// combines documented sleep, display, session, and protected-data signals with
/// public on-screen window metadata. It never reads window titles or pixels.
@MainActor
final class PresenceMonitor: NSObject {
    private enum PauseSignal: Hashable {
        case systemSleep
        case screenSleep
        case sessionInactive
        case protectedDataUnavailable
    }

    private let onChange: (Bool) -> Void
    private let systemPausedOverride: (() -> Bool)?
    private let clockOverride: (() -> ContinuousClock.Instant)?
    private let clock = ContinuousClock()
    private var signals: Set<PauseSignal> = []
    private var timer: Timer?
    private var lastReported: Bool?
    private var clearSince: ContinuousClock.Instant?

    init(onChange: @escaping (Bool) -> Void) {
        self.onChange = onChange
        systemPausedOverride = nil
        clockOverride = nil
        super.init()
    }

    /// A process-local probe lets notification checks run on a locked or headless Mac.
    init(systemPaused: @escaping () -> Bool,
         monotonicNow: @escaping () -> ContinuousClock.Instant,
         onChange: @escaping (Bool) -> Void) {
        self.onChange = onChange
        systemPausedOverride = systemPaused
        clockOverride = monotonicNow
        super.init()
    }

    deinit {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        NotificationCenter.default.removeObserver(self)
    }

    func start() {
        guard timer == nil else { return }

        let workspaceCenter = NSWorkspace.shared.notificationCenter
        let workspaceNames: [Notification.Name] = [
            NSWorkspace.willSleepNotification,
            NSWorkspace.didWakeNotification,
            NSWorkspace.screensDidSleepNotification,
            NSWorkspace.screensDidWakeNotification,
            NSWorkspace.sessionDidResignActiveNotification,
            NSWorkspace.sessionDidBecomeActiveNotification
        ]
        for name in workspaceNames {
            workspaceCenter.addObserver(self, selector: #selector(receive(_:)), name: name, object: nil)
        }

        let appNames: [Notification.Name] = [
            .NSApplicationProtectedDataWillBecomeUnavailable,
            .NSApplicationProtectedDataDidBecomeAvailable,
            NSApplication.didChangeScreenParametersNotification
        ]
        for name in appNames {
            NotificationCenter.default.addObserver(self, selector: #selector(receive(_:)), name: name, object: nil)
        }

        // A common-mode timer keeps the lock check running while a menu is open.
        let newTimer = Timer(timeInterval: 1, target: self, selector: #selector(poll(_:)), userInfo: nil, repeats: true)
        RunLoop.main.add(newTimer, forMode: .common)
        timer = newTimer
        refresh()
    }

    /// Stop observing, for app shutdown and for isolated integration tests.
    func stop() {
        timer?.invalidate()
        timer = nil
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        NotificationCenter.default.removeObserver(self)
        signals.removeAll()
        clearSince = nil
        lastReported = nil
    }

    @objc nonisolated private func receive(_ notification: Notification) {
        // Workspace notifications are not documented to arrive on the main actor.
        let name = notification.name.rawValue
        Task { @MainActor [weak self] in
            self?.handleNotification(name)
        }
    }

    @objc nonisolated private func poll(_ timer: Timer) {
        Task { @MainActor [weak self] in
            self?.refresh()
        }
    }

    private func handleNotification(_ name: String) {
        switch name {
        case NSWorkspace.willSleepNotification.rawValue:
            signals.insert(.systemSleep)
        case NSWorkspace.didWakeNotification.rawValue:
            signals.remove(.systemSleep)
        case NSWorkspace.screensDidSleepNotification.rawValue:
            signals.insert(.screenSleep)
        case NSWorkspace.screensDidWakeNotification.rawValue:
            signals.remove(.screenSleep)
        case NSWorkspace.sessionDidResignActiveNotification.rawValue:
            signals.insert(.sessionInactive)
        case NSWorkspace.sessionDidBecomeActiveNotification.rawValue:
            signals.remove(.sessionInactive)
        case Notification.Name.NSApplicationProtectedDataWillBecomeUnavailable.rawValue:
            signals.insert(.protectedDataUnavailable)
        case Notification.Name.NSApplicationProtectedDataDidBecomeAvailable.rawValue:
            signals.remove(.protectedDataUnavailable)
        default:
            break // Display changes still require a fresh screen snapshot.
        }
        refresh()
    }

    private func refresh() {
        guard timer != nil else { return }

        let shouldPause = !signals.isEmpty || (systemPausedOverride?() ?? systemShouldPause())

        if shouldPause {
            clearSince = nil
            publish(true)
        } else if lastReported == true {
            // Several wake notifications can arrive in one instant. Require one
            // full second of clear monotonic time, even if they cause many polls.
            let now = clockOverride?() ?? clock.now
            if let clearSince {
                if clearSince.duration(to: now) >= .seconds(1) { publish(false) }
            } else {
                clearSince = now
            }
        } else {
            publish(false)
        }
    }

    private func systemShouldPause() -> Bool {
        !NSApp.isProtectedDataAvailable
            || !isCurrentSessionOnConsole()
            || areAllScreensAsleep()
            || isLoginWindowOnScreen()
    }

    private func publish(_ paused: Bool) {
        guard lastReported != paused else { return }
        lastReported = paused
        onChange(paused)
    }

    private func isCurrentSessionOnConsole() -> Bool {
        guard let dictionary = CGSessionCopyCurrentDictionary() as? [String: Any],
              let onConsole = dictionary[kCGSessionOnConsoleKey as String] as? NSNumber else {
            // The session dictionary can be absent in a non-GUI test process.
            return true
        }
        return onConsole.boolValue
    }

    private func areAllScreensAsleep() -> Bool {
        let displayIDs = NSScreen.screens.compactMap { screen -> CGDirectDisplayID? in
            let key = NSDeviceDescriptionKey("NSScreenNumber")
            return (screen.deviceDescription[key] as? NSNumber)?.uint32Value
        }
        guard !displayIDs.isEmpty else { return false }
        return displayIDs.allSatisfy { CGDisplayIsAsleep($0) != 0 }
    }

    private func isLoginWindowOnScreen() -> Bool {
        if let frontmost = NSWorkspace.shared.frontmostApplication,
           isLoginWindow(frontmost) {
            return true
        }

        guard let windows = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID
        ) as? [[String: Any]] else { return false }

        // `kCGWindowOwnerName` identifies the owning process; `kCGWindowName`
        // (the window title) is intentionally never queried. A size threshold
        // avoids treating tiny loginwindow helper windows as the lock screen.
        return windows.contains { window in
            let owner = window[kCGWindowOwnerName as String] as? String
            guard owner == "loginwindow",
                  let bounds = window[kCGWindowBounds as String] as? [String: Any] else {
                return false
            }
            let width = (bounds["Width"] as? NSNumber)?.doubleValue ?? 0
            let height = (bounds["Height"] as? NSNumber)?.doubleValue ?? 0
            let alpha = (window[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1
            return width >= 200 && height >= 100 && alpha > 0.01
        }
    }

    private func isLoginWindow(_ app: NSRunningApplication) -> Bool {
        app.bundleIdentifier == "com.apple.loginwindow"
            || app.executableURL?.lastPathComponent == "loginwindow"
    }
}
