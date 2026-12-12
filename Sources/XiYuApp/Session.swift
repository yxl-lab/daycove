import AppKit
import SwiftUI
import XiYuCore

extension ReminderKind {
    var symbol: String {
        switch self {
        case .water: return "drop.fill"
        case .eyes: return "eye.fill"
        case .stretch: return "figure.flexibility"
        }
    }
    var tint: Color {
        switch self {
        case .water: return Color.adaptive(0x146B8F, 0x84D2EA)
        case .eyes: return .tide
        case .stretch: return Color.adaptive(0xA84C21, 0xF5B587)
        }
    }
}

extension TimeInterval {
    var countdown: String {
        let total = Int(ceil(min(max(0, self), 86400)))
        if total >= 3600 {
            return String(format: "%d:%02d:%02d", total / 3600, total / 60 % 60, total % 60)
        }
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

@MainActor
final class Session: ObservableObject {

    private static let key = "reminders.v1"
    private static let pauseKey = "paused.v1"
    private static let optionsKey = "preferences.v1"
    @Published private(set) var engine: ReminderEngine
    @Published private(set) var away = false
    @Published private(set) var quiet = false
    @Published var page: AppPage = .reminders
    @Published var preferences: Preferences {
        didSet {
            guard preferences != oldValue else { return }
            if oldValue.language != preferences.language { optionsChanged?(preferences.language) }
            if !inMemory { defaults.set(try? JSONEncoder().encode(preferences), forKey: Self.optionsKey) }
            quiet = preferences.isQuiet(at: Date())
            sync()
        }
    }
    @Published private(set) var journal = HealthJournal()
    @Published private(set) var today = HealthJournal().summary(period: .day, containing: Date())
    @Published private(set) var storageError = false
    @Published private(set) var lastLog: UUID?
    private let store = JournalStore()
    private let defaults = UserDefaults.standard
    private var failedToLoad = false
    private var activeID: UUID?
    private var startDuration: TimeInterval = 0
    private(set) var startedByUser = false
    let quick: Bool
    private let inMemory: Bool
    private let clock = SuspendingClock()
    private var baseline: SuspendingClock.Instant?
    private var timer: Timer?
    var presentationChanged: (() -> Void)?
    var monitorNeeded: ((Bool) -> Void)?
    var optionsChanged: ((AppLanguage) -> Void)?
    var t: AppLanguage { preferences.language }
    var snoozeDelay: TimeInterval { quick ? 5 : 300 }
    var enabled: Bool { ReminderKind.allCases.contains { engine.remainingSeconds(for: $0) != nil } }
    var glass: String { t.volume(preferences.glassML, ounces: preferences.ounces) }
    var feedbackText: String {
        guard let lastLog, let last = journal.entries.last(where: { $0.id == lastLog }) else {
            return t("已记录","Logged")
        }
        let name = last.waterMilliliters.map { t.volume($0, ounces: preferences.ounces) } ?? t.name(last.kind)
        return t("已记录 · \(name)", "Logged · \(name)")
    }

    init(quick: Bool, inMemory: Bool = false) {
        self.inMemory = quick || inMemory
        self.quick = quick
        var settings = ReminderSettings()
        var options = Preferences()
        if quick {
            settings.water = .init(enabled: false, intervalSeconds: 8, durationSeconds: 4)
            settings.eyes = .init(enabled: false, intervalSeconds: 12, durationSeconds: 8)
            settings.stretch = .init(enabled: false, intervalSeconds: 18, durationSeconds: 9)
        } else if !inMemory {
            if let data = UserDefaults.standard.data(forKey: Self.key),
               let saved = try? JSONDecoder().decode(ReminderSettings.self, from: data) {
                settings = saved
            }
            if let data = UserDefaults.standard.data(forKey: Self.optionsKey),
               let saved = try? JSONDecoder().decode(Preferences.self, from: data) {
                options = saved
            }
        }
        preferences = options
        quiet = options.isQuiet(at: Date())
        engine = ReminderEngine(settings: settings)
        if !self.inMemory {
            if defaults.bool(forKey: Self.pauseKey) { engine.pause() }
            do { journal = try store.load() }
            catch { failedToLoad = true; storageError = true }
        }
        refreshDay()
    }

    var upcoming: (ReminderKind, TimeInterval)? {
        ReminderKind.allCases.compactMap { kind in
            engine.remainingSeconds(for: kind).map { (kind, $0) }
        }.min { $0.1 < $1.1 }
    }
    var summary: String {
        if away || engine.isPaused { return t("提醒已暂停","Reminders paused") }
        if let current = engine.activeReminder {
            return "\(t.name(current.kind))  ·  \(current.remainingSeconds.countdown)"
        }
        guard let (kind, seconds) = upcoming else { return t("选择适合你的提醒","Choose the reminders that fit your day") }
        if quiet { return t("当前为免打扰时段","Outside reminder hours") }
        let time = t.time(Date().addingTimeInterval(seconds))
        return t("下次\(t.name(kind))  \(time)", "\(t.name(kind)) at \(time)") + "   ·   " + seconds.countdown
    }

    func configure(_ kind: ReminderKind, _ change: (inout ReminderConfiguration) -> Void) {
        var settings = engine.settings
        var config = settings.configuration(for: kind)
        change(&config)
        settings.setConfiguration(config, for: kind)
        guard settings != engine.settings else { return }
        tick()
        engine.updateSettings(settings)
        if !inMemory { defaults.set(try? JSONEncoder().encode(engine.settings), forKey: Self.key) }
        sync()
    }

    func togglePause() {
        if engine.isPaused { engine.resume() } else { engine.pause() }
        if !inMemory { defaults.set(engine.isPaused, forKey: Self.pauseKey) }
        sync()
    }

    func setAway(_ newValue: Bool) {
        guard away != newValue else { return }
        away = newValue
        if away { engine.skipActive() } else { refreshDay() }
        sync()
    }
    func start(_ kind: ReminderKind) {
        guard !away, engine.activeReminder == nil, !engine.isPaused else { return }
        engine.startNow(kind)
        startedByUser = true
        sync()
    }
    func dismissForSwitch() { finish(.skipped) }
    func skip() { finish(.skipped) }
    func confirm() { finish(.confirmed) }
    func snooze() { finish(.snoozed) }
    func cancelSnooze(_ kind: ReminderKind) { engine.cancelSnooze(for: kind); sync() }

    private func finish(_ outcome: JournalOutcome) {
        guard let active = engine.activeReminder else { return }
        record(active, outcome: outcome)
        if outcome == .snoozed { engine.snoozeActive(for: snoozeDelay) }
        else { engine.finishActive() }
        sync()
    }
    private func record(_ active: ActiveReminder, outcome: JournalOutcome) {
        guard let id = activeID else { return }
        let drank = active.kind == .water && outcome == .confirmed
        let rest = active.kind != .water && (outcome == .completed || outcome == .confirmed)
        let elapsed = outcome == .completed ? startDuration : max(0, startDuration - active.remainingSeconds)
        var next = journal
        if let entry = next.record(kind: active.kind, outcome: outcome,
            waterMilliliters: drank ? preferences.glassML : nil,
            durationSeconds: rest ? Int(elapsed.rounded()) : nil, id: id), persist(next) {
            if outcome == .confirmed { feedback(entry.id) }
        }
    }

    func log(_ kind: ReminderKind) {
        guard engine.activeReminder == nil else { return }
        var next = journal
        if let entry = next.record(kind: kind, outcome: .confirmed, source: .manual,
            waterMilliliters: kind == .water ? preferences.glassML : nil), persist(next) { feedback(entry.id) }
    }
    private func feedback(_ id: UUID) {
        lastLog = id
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            if self?.lastLog == id { self?.lastLog = nil }
        }
    }
    func removeEntry(_ id: UUID) {
        var next = journal
        if next.remove(id: id), persist(next), id == lastLog { lastLog = nil }
    }
    func clearHistory() {
        if persist(HealthJournal()) { lastLog = nil }
    }
    private func persist(_ next: HealthJournal) -> Bool {
        guard !failedToLoad else { return false }
        do {
            if !inMemory { try store.save(next) }
            journal = next
            refreshDay()
            storageError = false
            return true
        } catch { storageError = true; return false }
    }

    @objc func refreshDay() {
        today = journal.summary(period: .day, containing: Date())
    }

    private func sync() {
        timer?.invalidate()
        timer = nil
        baseline = nil
        if let active = engine.activeReminder {
            if activeID == nil { activeID = UUID(); startDuration = active.remainingSeconds }
        } else {
            activeID = nil
            startedByUser = false
        }
        quiet = preferences.isQuiet(at: Date())
        let tracking = !engine.isPaused && (enabled || engine.activeReminder != nil)
        monitorNeeded?(tracking || away)
        if !away && tracking {
            baseline = clock.now
            let period = engine.activeReminder != nil || quick ? 0.25 : (quiet ? 5.0 : 1.0)
            let source = Timer(timeInterval: period, target: self, selector: #selector(tick),
                               userInfo: nil, repeats: true)
            source.tolerance = period * 0.08
            RunLoop.main.add(source, forMode: .common)
            timer = source
        }
        presentationChanged?()
    }

    func startClock() {
        NotificationCenter.default.addObserver(self, selector: #selector(refreshDay),
            name: .NSCalendarDayChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(refreshDay),
            name: .NSSystemTimeZoneDidChange, object: nil)
        sync()
    }

    @objc private func tick() {
        guard let previous = baseline, !away else { return }
        let now = clock.now
        baseline = now
        if preferences.isQuiet(at: Date()) != quiet { sync(); return }
        let active = engine.activeReminder
        guard !quiet || active != nil else { return }
        let delta = previous.duration(to: now).components
        let seconds = Double(delta.seconds) + Double(delta.attoseconds) / 1e18
        // The suspending clock already excludes system sleep. Keep quiet reading
        // time even when macOS coalesces timer callbacks for a background app.
        guard seconds > 0 else { return }
        let events = engine.advance(by: seconds)
        if let active, engine.activeReminder == nil { record(active, outcome: .completed) }
        if !events.isEmpty { sync() }
    }
}
