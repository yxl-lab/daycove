import Foundation
import XiYuCore

private struct JournalTestFailure: Error, CustomStringConvertible {
    let description: String
}

private func check<T: Equatable>(_ actual: T, _ expected: T, _ label: String) throws {
    guard actual == expected else {
        throw JournalTestFailure(description: "\(label): expected \(expected), got \(actual)")
    }
}

private func newYorkCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York")!
    calendar.firstWeekday = 2
    return calendar
}

private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12,
                  calendar: Calendar) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
}

private func testJournalOutcomesAndUndo() throws {
    var journal = HealthJournal()
    let firstID = UUID()
    let first = journal.record(kind: .water, outcome: .confirmed, source: .manual,
                               waterMilliliters: 250, id: firstID)
    try check(first?.waterMilliliters, 250, "manual water amount")
    try check(journal.record(kind: .water, outcome: .confirmed, source: .manual,
                             waterMilliliters: 500, id: firstID), nil, "same event ID is idempotent")
    try check(journal.entries.count, 1, "duplicate did not append")

    journal.record(kind: .eyes, outcome: .confirmed, durationSeconds: 12)
    journal.record(kind: .eyes, outcome: .completed, durationSeconds: 20)
    journal.record(kind: .stretch, outcome: .snoozed)
    journal.record(kind: .stretch, outcome: .skipped)
    try check(journal.entries.map(\.outcome),
              [.confirmed, .confirmed, .completed, .snoozed, .skipped], "four outcomes recorded")
    try check(journal.record(kind: .water, outcome: .completed, waterMilliliters: 200), nil,
              "a timed-out water prompt cannot count as drinking")
    try check(journal.record(kind: .stretch, outcome: .skipped, durationSeconds: 20), nil,
              "skipped break cannot count rest time")
    try check(journal.record(kind: .eyes, outcome: .snoozed, source: .manual), nil,
              "manual logging records an action, not a deferred reminder")

    try check(journal.undoLast()?.outcome, .skipped, "undo removes most recent record")
    try check(journal.remove(id: firstID), true, "remove specific record")
    try check(journal.remove(id: firstID), false, "repeated removal does nothing")
    try check(journal.clear(), true, "clear nonempty journal")
    try check(journal.clear(), false, "clearing empty journal does not change it")
    try check(journal.entries.count, 0, "all entries removed")
}

private func testLocalDayAndDST() throws {
    let calendar = newYorkCalendar()
    var journal = HealthJournal()
    journal.record(kind: .water, outcome: .confirmed, source: .manual,
                   waterMilliliters: 200, at: date(2024, 3, 10, 1, calendar: calendar))
    journal.record(kind: .water, outcome: .confirmed, source: .manual,
                   waterMilliliters: 300, at: date(2024, 3, 10, 3, calendar: calendar))
    journal.record(kind: .water, outcome: .confirmed, source: .manual,
                   waterMilliliters: 150, at: date(2024, 3, 11, 0, calendar: calendar))

    let march10 = journal.summary(period: .day, containing: date(2024, 3, 10, calendar: calendar),
                                  calendar: calendar)
    try check(march10.interval.duration, 23 * 3600, "spring DST day is 23 hours")
    try check(march10.waterMilliliters, 500, "local day groups both sides of DST jump")
    try check(march10.entryCount, 2, "next local midnight is exclusive")
    let comparison = journal.comparison(period: .day,
                                        containing: date(2024, 3, 11, calendar: calendar),
                                        calendar: calendar)
    try check(comparison.previous.waterMilliliters, 500, "previous day across DST")
    try check(comparison.current.waterMilliliters, 150, "current day after DST")
    try check(comparison.waterMillilitersDelta, -350, "day over day delta")
}

private func testWeekMonthTrendAndRestDuration() throws {
    let calendar = newYorkCalendar()
    var journal = HealthJournal()
    journal.record(kind: .water, outcome: .confirmed, source: .manual,
                   waterMilliliters: 100, at: date(2024, 2, 29, calendar: calendar))
    journal.record(kind: .water, outcome: .confirmed, source: .manual,
                   waterMilliliters: 200, at: date(2024, 3, 4, calendar: calendar))
    journal.record(kind: .eyes, outcome: .confirmed, durationSeconds: 12,
                   at: date(2024, 3, 10, calendar: calendar))
    journal.record(kind: .stretch, outcome: .completed, durationSeconds: 90,
                   at: date(2024, 3, 11, calendar: calendar))
    journal.record(kind: .eyes, outcome: .snoozed,
                   at: date(2024, 3, 11, calendar: calendar))
    journal.record(kind: .eyes, outcome: .skipped,
                   at: date(2024, 3, 11, calendar: calendar))
    journal.record(kind: .water, outcome: .confirmed, source: .manual,
                   waterMilliliters: 400, at: date(2024, 4, 1, calendar: calendar))

    let week = journal.summary(period: .week, containing: date(2024, 3, 10, calendar: calendar),
                               calendar: calendar)
    try check(week.waterMilliliters, 200, "week starts Monday in supplied calendar")
    try check(week.count(kind: .eyes, outcome: .confirmed), 1, "weekly confirmed eyes")
    try check(week.count(kind: .stretch, outcome: .completed), 0, "Monday belongs to next week")
    let nextWeek = journal.summary(period: .week,
                                   containing: date(2024, 3, 11, calendar: calendar),
                                   calendar: calendar)
    try check(nextWeek.count(kind: .stretch, outcome: .completed), 1, "next week stretch")

    let month = journal.summary(period: .month,
                                containing: date(2024, 3, 15, calendar: calendar),
                                calendar: calendar)
    try check(month.waterMilliliters, 200, "March water only")
    try check(month.totalRestSeconds, 102, "monthly actual rest duration")
    try check(month.restSeconds(for: .eyes), 12, "eye rest duration")
    try check(month.restSeconds(for: .stretch), 90, "stretch rest duration")
    try check(month.count(kind: .eyes, outcome: .snoozed), 1, "snoozed count")
    try check(month.count(kind: .eyes, outcome: .skipped), 1, "skipped count")
    let marchCompared = journal.comparison(period: .month,
                                           containing: date(2024, 3, 15, calendar: calendar),
                                           calendar: calendar)
    try check(marchCompared.previous.waterMilliliters, 100, "previous leap February")
    try check(marchCompared.waterMillilitersDelta, 100, "month over month water")

    let trend = journal.trend(period: .month, endingAt: date(2024, 4, 2, calendar: calendar),
                              count: 3, calendar: calendar)
    try check(trend.map(\.waterMilliliters), [100, 200, 400], "trend oldest to newest")
    try check(journal.trend(period: .month, endingAt: Date(), count: 0).count, 0,
              "zero-length trend")
}

private func testStoreRoundTripAndNoDuplicateWrite() throws {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("DaycoveJournalTests-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let store = JournalStore(url: directory.appendingPathComponent("journal.json"))
    try check(store.load().entries.count, 0, "missing file loads empty journal")
    var journal = HealthJournal()
    journal.record(kind: .water, outcome: .confirmed, source: .manual, waterMilliliters: 250)
    try check(store.save(journal), true, "first save writes")
    let bytes = try Data(contentsOf: store.url)
    try check(store.save(journal), false, "unchanged save skips disk write")
    try check(Data(contentsOf: store.url), bytes, "same bytes after no-op save")
    try check(store.load(), journal, "JSON round trip")
    let attributes = try FileManager.default.attributesOfItem(atPath: store.url.path)
    try check((attributes[.posixPermissions] as? NSNumber)?.intValue, 0o600,
              "journal file is user-readable only")
    journal.undoLast()
    try check(store.save(journal), true, "undo is persisted")
    try check(store.load().entries.count, 0, "persisted undo")
    try check(JournalStore.defaultURL.path.hasSuffix("/Daycove/health-journal.json"), true,
              "default store stays in app-specific Application Support folder")
}

func journalTests() -> [(String, () throws -> Void)] {
    [
        ("journal outcomes and undo", testJournalOutcomesAndUndo),
        ("journal local day and DST", testLocalDayAndDST),
        ("journal week month trend", testWeekMonthTrendAndRestDuration),
        ("journal store and no duplicate write", testStoreRoundTripAndNoDuplicateWrite)
    ]
}
