import Foundation
import CoreGraphics
import XiYuCore

private struct TestFailure: Error, CustomStringConvertible {
    let description: String
}

private func expect<T: Equatable>(_ actual: T, _ expected: T, _ message: String) throws {
    guard actual == expected else {
        throw TestFailure(description: "\(message): expected \(expected), got \(actual)")
    }
}

private func expectClose(_ actual: TimeInterval?, _ expected: TimeInterval, _ message: String) throws {
    guard let actual, abs(actual - expected) < 0.000_001 else {
        throw TestFailure(description: "\(message): expected \(expected), got \(String(describing: actual))")
    }
}

private func configuration(_ interval: TimeInterval, _ duration: TimeInterval = 2) -> ReminderConfiguration {
    ReminderConfiguration(enabled: true, intervalSeconds: interval, durationSeconds: duration)
}

private func testDefaultsAndPersistence() throws {
    let settings = ReminderSettings()
    for kind in ReminderKind.allCases {
        try expect(settings.configuration(for: kind).enabled, false, "\(kind) starts disabled")
    }
    try expect(settings.eyes.intervalSeconds, 45 * 60, "eye interval")
    try expect(settings.eyes.durationSeconds, 20, "eye duration")
    try expect(JSONDecoder().decode(ReminderSettings.self, from: JSONEncoder().encode(settings)), settings, "settings JSON round trip")
    let engine = ReminderEngine(settings: settings)
    try expect(engine.remainingSeconds(for: .eyes), nil, "disabled schedule is absent")
}

private func testIndependentSchedules() throws {
    var engine = ReminderEngine(settings: ReminderSettings(
        water: configuration(5),
        eyes: configuration(9, 3)
    ))
    try expect(engine.advance(by: 5), [.present(.water)], "water arrives first")
    try expectClose(engine.remainingSeconds(for: .eyes), 4, "eye work clock")
    try expect(engine.advance(by: 2), [.dismiss(.water)], "water auto dismissal")
    try expectClose(engine.remainingSeconds(for: .eyes), 4, "work clock freezes during reminder")
    try expect(engine.advance(by: 4), [.present(.eyes)], "eye arrives independently")
    try expectClose(engine.activeReminder?.remainingSeconds, 3, "eye rest starts")
}

private func testPriorityAndNoStack() throws {
    var engine = ReminderEngine(settings: ReminderSettings(
        water: configuration(5), eyes: configuration(5), stretch: configuration(5)
    ))
    try expect(engine.advance(by: 5), [.present(.eyes)], "eye wins simultaneous conflict")
    try expect(engine.advance(by: 2), [.dismiss(.eyes)], "eye ends")
    try expect(engine.advance(by: 0.1), [], "no queued pop immediately after eye")
    try expectClose(engine.remainingSeconds(for: .stretch), 1.9, "stretch is staggered")
    try expectClose(engine.remainingSeconds(for: .water), 1.9, "water is staggered")
    try expect(engine.advance(by: 1.9), [.present(.stretch)], "stretch eventually gets its turn")
    try expect(engine.advance(by: 2), [.dismiss(.stretch)], "stretch ends")
    var sawWater = false
    for _ in 0..<12 {
        for event in engine.advance(by: 1) {
            if event == .present(.water) { sawWater = true }
        }
    }
    try expect(sawWater, true, "water does not starve under equal intervals")
}

private func testImminentHigherPriorityWins() throws {
    var engine = ReminderEngine(settings: ReminderSettings(
        eyes: configuration(10), stretch: configuration(9.5)
    ))
    try expect(engine.advance(by: 9.5), [], "stretch yields to imminent eye reminder")
    try expectClose(engine.remainingSeconds(for: .stretch), 4.3, "deferred stretch waits beyond eye due time")
    try expect(engine.advance(by: 0.5), [.present(.eyes)], "eye appears at due time")
}

private func testSnoozeSkipAndCountdown() throws {
    var engine = ReminderEngine(settings: ReminderSettings(eyes: configuration(5, 2)))
    try expect(engine.advance(by: 5), [.present(.eyes)], "eye due")
    try expect(engine.snoozeActive(for: 3), [.dismiss(.eyes)], "snooze hides eye reminder")
    try expectClose(engine.remainingSeconds(for: .eyes), 3, "snooze schedule")
    try expect(engine.advance(by: 2), [], "snooze has not expired")
    try expect(engine.advance(by: 1), [.present(.eyes)], "snooze expires")
    try expect(engine.advance(by: 1), [], "rest countdown continues")
    try expectClose(engine.activeReminder?.remainingSeconds, 1, "rest countdown value")
    try expect(engine.advance(by: 1), [.dismiss(.eyes)], "rest finishes automatically")
    try expect(engine.advance(by: 5), [.present(.eyes)], "next work cycle")
    try expect(engine.skipActive(), [.dismiss(.eyes)], "skip dismisses reminder")
    try expectClose(engine.remainingSeconds(for: .eyes), 5, "skip leaves fresh cycle")
}

private func testManualStartAndPause() throws {
    var engine = ReminderEngine()
    try expect(engine.startNow(.water), [.present(.water)], "manual start works for disabled kind")
    try expect(engine.advance(by: 6), [.dismiss(.water)], "manual reminder auto dismisses")
    try expect(engine.remainingSeconds(for: .water), nil, "manual start does not enable automatic schedule")

    engine.updateSettings(ReminderSettings(water: configuration(4)))
    try expect(engine.advance(by: 2), [], "half of interval")
    try expect(engine.pause(), [], "pause without visible reminder")
    try expect(engine.advance(by: 100), [], "paused time is ignored")
    try expectClose(engine.remainingSeconds(for: .water), 2, "paused clock is frozen")
    engine.resume()
    try expect(engine.advance(by: 2), [.present(.water)], "resumed clock completes")
    try expect(engine.pause(), [.dismiss(.water)], "pause removes visible reminder")
    try expect(engine.activeReminder, nil, "no visible reminder after pause")
}

private func testManualStartStaggersNearbyReminder() throws {
    var engine = ReminderEngine(settings: ReminderSettings(
        water: configuration(5), eyes: configuration(5)
    ))
    try expect(engine.advance(by: 4), [], "both are nearly due")
    try expect(engine.startNow(.stretch), [.present(.stretch)], "manual stretch starts")
    try expectClose(engine.remainingSeconds(for: .eyes), 2, "manual start defers near eye reminder")
    try expectClose(engine.remainingSeconds(for: .water), 2, "manual start defers near water reminder")
    try expect(engine.advance(by: 90), [.dismiss(.stretch)], "manual stretch ends")
    try expect(engine.advance(by: 1), [], "no immediate reminder after manual stretch")
}

private func testOneShotSnoozeWhileDisabled() throws {
    var engine = ReminderEngine()
    try expect(engine.startNow(.eyes), [.present(.eyes)], "manual eye reminder")
    try expect(engine.snoozeActive(for: 3), [.dismiss(.eyes)], "snoozing disabled kind")
    try expect(engine.settings.eyes.enabled, false, "snooze does not enable automatic schedule")
    try expect(engine.isOneShotSnoozed(for: .eyes), true, "one-shot state is visible")
    try expectClose(engine.remainingSeconds(for: .eyes), 3, "one-shot countdown is visible")
    try expect(engine.advance(by: 3), [.present(.eyes)], "one-shot fires once")
    try expect(engine.isOneShotSnoozed(for: .eyes), false, "one-shot is consumed")
    try expect(engine.advance(by: 20), [.dismiss(.eyes)], "one-shot finishes")
    try expect(engine.advance(by: 10_000), [], "disabled kind does not recur")
    try expect(engine.remainingSeconds(for: .eyes), nil, "no schedule after one-shot")

    engine.startNow(.eyes)
    engine.snoozeActive(for: 10)
    engine.cancelSnooze(for: .eyes)
    try expect(engine.remainingSeconds(for: .eyes), nil, "one-shot can be canceled")
}

private func testSettingsChangesAndLargeDelta() throws {
    var engine = ReminderEngine(settings: ReminderSettings(eyes: configuration(5)))
    try expect(engine.advance(by: 5_000), [.present(.eyes)], "large delta shows at most one reminder")
    var disabled = ReminderSettings()
    try expect(engine.updateSettings(disabled), [.dismiss(.eyes)], "disabling active kind dismisses it")
    try expect(engine.advance(by: 5_000), [], "disabled kind stays silent")
    disabled.eyes = configuration(7)
    engine.updateSettings(disabled)
    try expectClose(engine.remainingSeconds(for: .eyes), 7, "reenabling starts a fresh interval")
    try expect(engine.advance(by: -1), [], "negative delta is ignored")
    try expect(engine.advance(by: .infinity), [], "infinite delta is ignored")
    try expectClose(engine.remainingSeconds(for: .eyes), 7, "invalid deltas do not affect interval")
}

private func testNotchAnchorOnShiftedScreens() throws {
    let normal = CGRect(x: 0, y: 0, width: 1512, height: 982)
    let anchor = ScreenLayout.anchor(
        frame: normal, builtIn: true, safeTop: 38,
        left: CGRect(x: 0, y: 944, width: 706, height: 38),
        right: CGRect(x: 806, y: 944, width: 706, height: 38)
    )
    try expect(anchor, CGPoint(x: 756, y: 944), "notch anchor is centered below safe top")

    // A built-in display can have a negative origin when another display is primary.
    let shifted = CGRect(x: -1512, y: -100, width: 1512, height: 982)
    let shiftedAnchor = ScreenLayout.anchor(
        frame: shifted, builtIn: true, safeTop: 38,
        left: CGRect(x: -1512, y: 844, width: 706, height: 38),
        right: CGRect(x: -706, y: 844, width: 706, height: 38)
    )
    try expect(shiftedAnchor, CGPoint(x: -756, y: 844), "negative-origin notch anchor")
}

private func testNoNotchOrExternalScreenFallsBack() throws {
    let screen = CGRect(x: -1920, y: 0, width: 1920, height: 1080)
    let left = CGRect(x: -1920, y: 1040, width: 880, height: 40)
    let right = CGRect(x: -800, y: 1040, width: 800, height: 40)
    try expect(ScreenLayout.anchor(frame: screen, builtIn: false, safeTop: 40,
                                   left: left, right: right), nil, "external screen uses menu bar")
    try expect(ScreenLayout.anchor(frame: screen, builtIn: true, safeTop: 0,
                                   left: left, right: right), nil, "no notch uses menu bar")
    try expect(ScreenLayout.anchor(frame: screen, builtIn: true, safeTop: 40,
                                   left: nil, right: right), nil, "missing safe area uses menu bar")
    try expect(ScreenLayout.anchor(frame: screen, builtIn: true, safeTop: 40,
                                   left: right, right: left), nil, "reversed safe areas use menu bar")
}

private func testPanelStaysInsideNegativeOriginScreen() throws {
    let screen = CGRect(x: -1920, y: -200, width: 1920, height: 1080)
    let size = CGSize(width: 320, height: 240)
    let points = [
        CGPoint(x: -1910, y: 700),
        CGPoint(x: -10, y: 700),
        CGPoint(x: -960, y: -196),
        CGPoint(x: -960, y: 880)
    ]
    for point in points {
        let panel = ScreenLayout.panel(size: size, below: point, in: screen)
        guard panel.minX >= screen.minX + 8, panel.maxX <= screen.maxX - 8,
              panel.minY >= screen.minY + 8, panel.maxY <= screen.maxY else {
            throw TestFailure(description: "panel escaped screen at \(point): \(panel)")
        }
    }
    try expect(ScreenLayout.panel(size: size, below: points[0], in: screen).minX,
               screen.minX + 8, "left edge clamp")
    try expect(ScreenLayout.panel(size: size, below: points[1], in: screen).maxX,
               screen.maxX - 8, "right edge clamp")
    try expect(ScreenLayout.panel(size: size, below: points[2], in: screen).minY,
               screen.minY + 8, "bottom edge clamp")
}

struct XiYuCoreTests {
    static func main() throws {
        let tests: [(String, () throws -> Void)] = [
            ("defaults and persistence", testDefaultsAndPersistence),
            ("independent schedules", testIndependentSchedules),
            ("priority and no stack", testPriorityAndNoStack),
            ("imminent higher priority", testImminentHigherPriorityWins),
            ("snooze skip countdown", testSnoozeSkipAndCountdown),
            ("manual start and pause", testManualStartAndPause),
            ("manual start staggers near reminder", testManualStartStaggersNearbyReminder),
            ("one-shot snooze while disabled", testOneShotSnoozeWhileDisabled),
            ("settings changes and large delta", testSettingsChangesAndLargeDelta),
            ("notch anchor on shifted screens", testNotchAnchorOnShiftedScreens),
            ("no notch and external fallback", testNoNotchOrExternalScreenFallsBack),
            ("panel within negative screen", testPanelStaysInsideNegativeOriginScreen)
        ] + journalTests()
        for (name, test) in tests {
            try test()
            print("✓ \(name)")
        }
        print("\(tests.count) core tests passed")
    }
}

try XiYuCoreTests.main()
