import Foundation

public enum JournalOutcome: String, CaseIterable, Codable, Sendable {
    /// The user explicitly confirmed the action.
    case confirmed
    /// A rest countdown ended naturally; this never implies water was drunk.
    case completed
    case snoozed
    case skipped
}

public enum JournalSource: String, Codable, Sendable {
    case reminder
    case manual
}

public struct JournalEntry: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let at: Date
    public let kind: ReminderKind
    public let outcome: JournalOutcome
    public let source: JournalSource
    public let waterMilliliters: Int?
    public let durationSeconds: Int?

    public init(id: UUID, at: Date, kind: ReminderKind, outcome: JournalOutcome,
                source: JournalSource, waterMilliliters: Int?, durationSeconds: Int?) {
        self.id = id
        self.at = at
        self.kind = kind
        self.outcome = outcome
        self.source = source
        self.waterMilliliters = waterMilliliters
        self.durationSeconds = durationSeconds
    }
}

public enum JournalPeriod: String, CaseIterable, Codable, Sendable {
    case day
    case week
    case month

    public var calendarComponent: Calendar.Component {
        switch self {
        case .day: .day
        case .week: .weekOfYear
        case .month: .month
        }
    }
}

public struct JournalSummary: Equatable, Sendable {
    /// Calendar boundaries; the end is exclusive.
    public let interval: DateInterval
    public let waterMilliliters: Int
    public let totalRestSeconds: Int
    public let entryCount: Int

    private let counts: [ReminderKind: [JournalOutcome: Int]]
    private let restSecondsByKind: [ReminderKind: Int]

    public func count(kind: ReminderKind, outcome: JournalOutcome) -> Int {
        counts[kind]?[outcome] ?? 0
    }

    public func totalCount(for kind: ReminderKind) -> Int {
        counts[kind]?.values.reduce(0, +) ?? 0
    }

    public func restSeconds(for kind: ReminderKind) -> Int {
        restSecondsByKind[kind] ?? 0
    }

    fileprivate init(interval: DateInterval, entries: [JournalEntry]) {
        self.interval = interval
        entryCount = entries.count
        var counts: [ReminderKind: [JournalOutcome: Int]] = [:]
        var water = 0
        var rest = 0
        var restByKind: [ReminderKind: Int] = [:]
        for entry in entries {
            counts[entry.kind, default: [:]][entry.outcome, default: 0] += 1
            if entry.kind == .water, entry.outcome == .confirmed {
                water += entry.waterMilliliters ?? 0
            }
            if entry.kind != .water,
               entry.outcome == .confirmed || entry.outcome == .completed {
                let seconds = entry.durationSeconds ?? 0
                rest += seconds
                restByKind[entry.kind, default: 0] += seconds
            }
        }
        waterMilliliters = water
        totalRestSeconds = rest
        self.counts = counts
        restSecondsByKind = restByKind
    }
}

public struct JournalComparison: Equatable, Sendable {
    public let current: JournalSummary
    public let previous: JournalSummary

    public var waterMillilitersDelta: Int {
        current.waterMilliliters - previous.waterMilliliters
    }

    public var totalRestSecondsDelta: Int {
        current.totalRestSeconds - previous.totalRestSeconds
    }

    public func countDelta(kind: ReminderKind, outcome: JournalOutcome) -> Int {
        current.count(kind: kind, outcome: outcome) - previous.count(kind: kind, outcome: outcome)
    }
}

/// Local events only. The caller supplies a stable ID for reminder actions to
/// make repeated callbacks idempotent; manual entries may use the default UUID.
public struct HealthJournal: Codable, Equatable, Sendable {
    public private(set) var entries: [JournalEntry] = []

    public init() {}

    /// Returns nil if the ID already exists or the entry violates journal rules.
    @discardableResult
    public mutating func record(
        kind: ReminderKind,
        outcome: JournalOutcome,
        source: JournalSource = .reminder,
        waterMilliliters: Int? = nil,
        durationSeconds: Int? = nil,
        at: Date = Date(),
        id: UUID = UUID()
    ) -> JournalEntry? {
        guard !entries.contains(where: { $0.id == id }) else { return nil }
        guard source != .manual || outcome == .confirmed else { return nil }
        if let waterMilliliters {
            guard kind == .water, outcome == .confirmed, waterMilliliters > 0 else { return nil }
        }
        if let durationSeconds {
            guard kind != .water,
                  outcome == .confirmed || outcome == .completed,
                  durationSeconds >= 0 else { return nil }
        }
        let entry = JournalEntry(id: id, at: at, kind: kind, outcome: outcome,
                                 source: source, waterMilliliters: waterMilliliters,
                                 durationSeconds: durationSeconds)
        entries.append(entry)
        return entry
    }

    @discardableResult
    public mutating func undoLast() -> JournalEntry? {
        entries.popLast()
    }

    @discardableResult
    public mutating func remove(id: UUID) -> Bool {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return false }
        entries.remove(at: index)
        return true
    }

    @discardableResult
    public mutating func clear() -> Bool {
        guard !entries.isEmpty else { return false }
        entries.removeAll()
        return true
    }

    public func summary(period: JournalPeriod, containing date: Date,
                        calendar: Calendar = .current) -> JournalSummary {
        let interval = calendar.dateInterval(of: period.calendarComponent, for: date)!
        let matching = entries.filter { interval.contains($0.at) && $0.at < interval.end }
        return JournalSummary(interval: interval, entries: matching)
    }

    public func comparison(period: JournalPeriod, containing date: Date,
                           calendar: Calendar = .current) -> JournalComparison {
        let current = summary(period: period, containing: date, calendar: calendar)
        let previousDate = current.interval.start.addingTimeInterval(-1)
        let previous = summary(period: period, containing: previousDate, calendar: calendar)
        return JournalComparison(current: current, previous: previous)
    }

    /// Oldest to newest, ending with the period containing `date`.
    public func trend(period: JournalPeriod, endingAt date: Date, count: Int,
                      calendar: Calendar = .current) -> [JournalSummary] {
        guard count > 0 else { return [] }
        var output: [JournalSummary] = []
        var cursor = date
        for _ in 0..<count {
            let item = summary(period: period, containing: cursor, calendar: calendar)
            output.append(item)
            cursor = item.interval.start.addingTimeInterval(-1)
        }
        return output.reversed()
    }
}

/// Stores one JSON file in the user's Application Support directory by default.
/// No data is sent to a server or written as an analytics event.
public struct JournalStore: Sendable {
    public let url: URL

    public init(url: URL = JournalStore.defaultURL) {
        self.url = url
    }

    public static var defaultURL: URL {
        let fileManager = FileManager.default
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        return base.appendingPathComponent("Daycove", isDirectory: true)
            .appendingPathComponent("health-journal.json")
    }

    public func load() throws -> HealthJournal {
        guard FileManager.default.fileExists(atPath: url.path) else { return HealthJournal() }
        return try JSONDecoder().decode(HealthJournal.self, from: Data(contentsOf: url))
    }

    /// Returns false without touching the file when its JSON is unchanged.
    @discardableResult
    public func save(_ journal: HealthJournal) throws -> Bool {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(journal)
        if FileManager.default.fileExists(atPath: url.path),
           try Data(contentsOf: url) == data {
            return false
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        return true
    }
}
