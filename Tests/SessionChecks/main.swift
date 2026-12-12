import Foundation
import XiYuCore

@MainActor
private enum Check {
    static var count = 0

    static func that(_ condition: @autoclosure () -> Bool, _ message: String) {
        guard condition() else {
            fputs("FAIL: \(message)\n", stderr)
            exit(1)
        }
        count += 1
        print("PASS: \(message)")
    }

    static func runLoop(for seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    static func remaining(_ session: Session, _ kind: ReminderKind) -> TimeInterval {
        guard let value = session.engine.remainingSeconds(for: kind) else {
            fputs("FAIL: missing \(kind.rawValue) countdown\n", stderr)
            exit(1)
        }
        return value
    }

    static func close(_ actual: TimeInterval, _ expected: TimeInterval, tolerance: TimeInterval,
                      _ message: String) {
        that(abs(actual - expected) <= tolerance, message)
    }

    static func stop(_ session: Session) {
        session.setAway(true)
        session.presentationChanged = nil
    }
}

@main
@MainActor
enum SessionChecks {
    static func main() {
        quietReadingAdvancesTimer()
        pauseFreezesTimer()
        awayFreezesAndWakeDoesNotBurst()
        journalDistinguishesOutcomes()
        unrelatedToggleAndLanguagePreserveProgress()
        print("Session checks passed: \(Check.count)")
    }

    private static func quietReadingAdvancesTimer() {
        let session = Session(quick: true)
        session.configure(.water) { $0.enabled = true; $0.intervalSeconds = 2.0 }
        session.startClock()
        let before = Check.remaining(session, .water)
        Check.runLoop(for: 0.75) // No mouse, keyboard, or activity event is generated.
        let after = Check.remaining(session, .water)
        Check.that(after < before - 0.40, "quiet reading counts as active time")
        Check.runLoop(for: 1.70)
        Check.that(session.engine.activeReminder?.kind == .water,
                   "real RunLoop timer presents a shortened water reminder")
        Check.stop(session)
    }

    private static func pauseFreezesTimer() {
        let session = Session(quick: true)
        session.configure(.water) { $0.enabled = true; $0.intervalSeconds = 2.0 }
        session.startClock()
        Check.runLoop(for: 0.75)
        let beforePause = Check.remaining(session, .water)
        session.togglePause()
        Check.runLoop(for: 1.60)
        Check.that(session.engine.isPaused, "pause state remains active")
        Check.close(Check.remaining(session, .water), beforePause, tolerance: 0.01,
                    "pause freezes the pending countdown")
        Check.that(session.engine.activeReminder == nil, "pause prevents presentation")
        session.togglePause()
        Check.runLoop(for: 0.35)
        Check.that(session.engine.activeReminder == nil, "resume does not present immediately")
        Check.runLoop(for: 1.45)
        Check.that(session.engine.activeReminder?.kind == .water,
                   "resume counts the saved remainder")
        Check.stop(session)
    }

    private static func awayFreezesAndWakeDoesNotBurst() {
        let session = Session(quick: true)
        session.configure(.eyes) { $0.enabled = true; $0.intervalSeconds = 2.1; $0.durationSeconds = 1 }
        session.configure(.water) { $0.enabled = true; $0.intervalSeconds = 2.4 }
        session.configure(.stretch) { $0.enabled = true; $0.intervalSeconds = 2.7 }
        session.startClock()
        Check.runLoop(for: 0.65)
        let before = ReminderKind.allCases.map { Check.remaining(session, $0) }
        session.setAway(true) // Simulates monitor output; never locks this Mac.
        Check.runLoop(for: 3.20) // Longer than every configured interval.
        Check.that(session.away && session.engine.activeReminder == nil,
                   "away session displays no reminder")
        for (index, kind) in ReminderKind.allCases.enumerated() {
            Check.close(Check.remaining(session, kind), before[index], tolerance: 0.01,
                        "away freezes \(kind.rawValue) countdown")
        }
        session.setAway(false)
        Check.that(session.engine.activeReminder == nil, "wake does not present missed reminders")
        Check.runLoop(for: 0.40)
        Check.that(session.engine.activeReminder == nil,
                   "wake does not burst shortly after return")
        Check.runLoop(for: 1.95)
        Check.that(session.engine.activeReminder?.kind == .eyes,
                   "wake resumes saved countdown and presents one due reminder")
        session.setAway(true)
        Check.that(session.engine.activeReminder == nil,
                   "going away dismisses an active reminder")
        Check.that(session.journal.entries.isEmpty,
                   "lock simulation does not record an unfinished rest as completed")
        Check.stop(session)
    }

    private static func journalDistinguishesOutcomes() {
        let session = Session(quick: true)
        session.configure(.eyes) { $0.durationSeconds = 1.0 }
        session.configure(.water) { $0.durationSeconds = 1.0 }
        session.startClock()

        session.start(.water)
        session.confirm()
        Check.that(session.journal.entries.count == 1 &&
                   session.journal.entries[0].outcome == .confirmed &&
                   session.journal.entries[0].waterMilliliters == session.preferences.glassML,
                   "explicit water confirmation records hydration")

        session.start(.eyes)
        session.confirm()
        Check.that(session.journal.entries.count == 2 &&
                   session.journal.entries[1].kind == .eyes &&
                   session.journal.entries[1].outcome == .confirmed,
                   "explicit eye confirmation records confirmed outcome")

        session.start(.eyes)
        Check.runLoop(for: 1.35)
        Check.that(session.engine.activeReminder == nil,
                   "eye countdown ends naturally")
        Check.that(session.journal.entries.count == 3 &&
                   session.journal.entries[2].kind == .eyes &&
                   session.journal.entries[2].outcome == .completed &&
                   session.journal.entries[2].durationSeconds == 1,
                   "natural eye end records completed outcome and duration")

        session.start(.water)
        Check.runLoop(for: 1.35)
        Check.that(session.journal.entries.count == 4 &&
                   session.journal.entries[3].kind == .water &&
                   session.journal.entries[3].outcome == .completed &&
                   session.journal.entries[3].waterMilliliters == nil,
                   "water timer ending does not assume water was drunk")
        Check.that(session.today.count(kind: .eyes, outcome: .confirmed) == 1 &&
                   session.today.count(kind: .eyes, outcome: .completed) == 1 &&
                   session.today.waterMilliliters == session.preferences.glassML,
                   "journal summary keeps confirmation and completion separate")
        Check.stop(session)
    }

    private static func unrelatedToggleAndLanguagePreserveProgress() {
        let session = Session(quick: true)
        session.configure(.water) { $0.enabled = true; $0.intervalSeconds = 3.0 }
        let clock = SuspendingClock()
        let started = clock.now
        session.startClock()
        Check.runLoop(for: 0.85)
        let before = Check.remaining(session, .water)
        Check.that(before < 2.60, "progress exists before setting changes")
        // configure() settles elapsed time synchronously. The last published
        // value may be up to a timer tick behind, so compare with wall time
        // on the same suspending clock, not the stale display value.
        session.configure(.eyes) { $0.enabled = true }
        let elapsed = started.duration(to: clock.now).components
        let expected = 3.0 - Double(elapsed.seconds) - Double(elapsed.attoseconds) / 1e18
        let settled = Check.remaining(session, .water)
        Check.close(settled, expected, tolerance: 0.10,
                    "enabling another reminder preserves water progress")
        session.configure(.eyes) { $0.enabled = false }
        Check.close(Check.remaining(session, .water), settled, tolerance: 0.10,
                    "disabling another reminder preserves water progress")
        session.preferences.language = .english
        Check.close(Check.remaining(session, .water), settled, tolerance: 0.10,
                    "language switch preserves water progress")
        session.preferences.language = .simplified
        Check.close(Check.remaining(session, .water), settled, tolerance: 0.10,
                    "switching language back preserves water progress")
        Check.stop(session)
    }
}
