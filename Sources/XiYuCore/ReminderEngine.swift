import Foundation

/// The three independent reminders managed by the app.
public enum ReminderKind: String, CaseIterable, Codable, Identifiable, Sendable {
    case water
    case eyes
    case stretch

    public var id: String { rawValue }
}

public struct ReminderConfiguration: Codable, Equatable, Sendable {
    public var enabled: Bool
    public var intervalSeconds: TimeInterval
    public var durationSeconds: TimeInterval

    public init(enabled: Bool, intervalSeconds: TimeInterval, durationSeconds: TimeInterval) {
        self.enabled = enabled
        self.intervalSeconds = intervalSeconds
        self.durationSeconds = durationSeconds
    }

    fileprivate var normalized: Self {
        Self(
            enabled: enabled,
            intervalSeconds: intervalSeconds.isFinite ? max(1, intervalSeconds) : 1,
            durationSeconds: durationSeconds.isFinite ? max(1, durationSeconds) : 1
        )
    }
}

public struct ReminderSettings: Codable, Equatable, Sendable {
    public var water: ReminderConfiguration
    public var eyes: ReminderConfiguration
    public var stretch: ReminderConfiguration

    /// Reminders start off until the user explicitly enables each one.
    public init(
        water: ReminderConfiguration = .init(enabled: false, intervalSeconds: 30 * 60, durationSeconds: 6),
        eyes: ReminderConfiguration = .init(enabled: false, intervalSeconds: 45 * 60, durationSeconds: 20),
        stretch: ReminderConfiguration = .init(enabled: false, intervalSeconds: 60 * 60, durationSeconds: 90)
    ) {
        self.water = water
        self.eyes = eyes
        self.stretch = stretch
    }

    public func configuration(for kind: ReminderKind) -> ReminderConfiguration {
        switch kind {
        case .water: water
        case .eyes: eyes
        case .stretch: stretch
        }
    }

    public mutating func setConfiguration(_ configuration: ReminderConfiguration, for kind: ReminderKind) {
        switch kind {
        case .water: water = configuration
        case .eyes: eyes = configuration
        case .stretch: stretch = configuration
        }
    }

    fileprivate var normalized: Self {
        Self(water: water.normalized, eyes: eyes.normalized, stretch: stretch.normalized)
    }
}

public struct ActiveReminder: Equatable, Sendable {
    public let kind: ReminderKind
    public fileprivate(set) var remainingSeconds: TimeInterval

    public init(kind: ReminderKind, remainingSeconds: TimeInterval) {
        self.kind = kind
        self.remainingSeconds = remainingSeconds
    }
}

public enum ReminderEvent: Equatable, Sendable {
    case present(ReminderKind)
    case dismiss(ReminderKind)
}

/// A deterministic scheduler. The caller supplies only seconds during which the
/// session is awake and unlocked; sleeping and locked time must not be passed in.
public struct ReminderEngine: Sendable {
    public private(set) var settings: ReminderSettings
    public private(set) var isPaused = false
    public private(set) var activeReminder: ActiveReminder?

    private var remaining: [ReminderKind: TimeInterval] = [:]
    private var oneShotSnoozes: [ReminderKind: TimeInterval] = [:]
    private var deferredTurns: [ReminderKind: Int] = [:]
    private static let priority: [ReminderKind] = [.eyes, .stretch, .water]

    public init(settings: ReminderSettings = .init()) {
        self.settings = settings.normalized
        for kind in ReminderKind.allCases {
            remaining[kind] = self.settings.configuration(for: kind).intervalSeconds
        }
    }

    /// Returns nil when neither an automatic schedule nor a one-shot snooze exists.
    /// Pausing freezes the returned value.
    public func remainingSeconds(for kind: ReminderKind) -> TimeInterval? {
        if settings.configuration(for: kind).enabled { return remaining[kind] }
        return oneShotSnoozes[kind]
    }

    public func isOneShotSnoozed(for kind: ReminderKind) -> Bool {
        oneShotSnoozes[kind] != nil
    }

    public mutating func cancelSnooze(for kind: ReminderKind) {
        oneShotSnoozes.removeValue(forKey: kind)
        deferredTurns.removeValue(forKey: kind)
    }

    /// Advance timers by active session time. At most one reminder is presented
    /// per call, even when a large delta crosses several intervals.
    @discardableResult
    public mutating func advance(by activeSeconds: TimeInterval) -> [ReminderEvent] {
        guard !isPaused, activeSeconds.isFinite, activeSeconds > 0 else { return [] }

        if var activeReminder {
            activeReminder.remainingSeconds = max(0, activeReminder.remainingSeconds - activeSeconds)
            if activeReminder.remainingSeconds == 0 {
                return finishActive()
            }
            self.activeReminder = activeReminder
            return []
        }

        for kind in ReminderKind.allCases where isScheduled(kind) {
            setRemaining(max(0, (remainingSeconds(for: kind) ?? 0) - activeSeconds), for: kind)
        }

        let due = Self.priority.filter { kind in
            isScheduled(kind) && remainingSeconds(for: kind) == 0
        }
        let orderedDue = due.sorted { lhs, rhs in
            let lhsDebt = deferredTurns[lhs, default: 0]
            let rhsDebt = deferredTurns[rhs, default: 0]
            if lhsDebt != rhsDebt { return lhsDebt > rhsDebt }
            return Self.priority.firstIndex(of: lhs)! < Self.priority.firstIndex(of: rhs)!
        }
        guard let candidate = orderedDue.first else { return [] }

        // When a more important reminder is imminent, let it take the slot.
        // The window scales down with short debug intervals.
        if deferredTurns[candidate, default: 0] == 0,
           let candidateIndex = Self.priority.firstIndex(of: candidate) {
            for higher in Self.priority.prefix(candidateIndex) where isScheduled(higher) {
                let gap = remainingSeconds(for: higher) ?? .infinity
                if gap <= collisionWindow(between: candidate, and: higher) {
                    for kind in due {
                        let delay = gap + collisionCooldown(between: kind, and: higher)
                        setRemaining(delay, for: kind)
                        deferredTurns[kind, default: 0] += 1
                    }
                    return []
                }
            }
        }

        // Nearby reminders are staggered, not discarded. An equal-frequency
        // lower-priority kind therefore still gets a turn in a later tick.
        for kind in ReminderKind.allCases where kind != candidate && isScheduled(kind) {
            let gap = remainingSeconds(for: kind) ?? .infinity
            if gap <= collisionWindow(between: candidate, and: kind) {
                setRemaining(max(gap, collisionCooldown(between: candidate, and: kind)), for: kind)
                deferredTurns[kind, default: 0] += 1
            }
        }
        consumeOrReset(candidate)
        deferredTurns.removeValue(forKey: candidate)
        activeReminder = ActiveReminder(
            kind: candidate,
            remainingSeconds: settings.configuration(for: candidate).durationSeconds
        )
        return [.present(candidate)]
    }

    /// Opens a reminder even if its automatic schedule is disabled.
    @discardableResult
    public mutating func startNow(_ kind: ReminderKind) -> [ReminderEvent] {
        guard !isPaused, activeReminder == nil else { return [] }
        for other in ReminderKind.allCases where other != kind && isScheduled(other) {
            let gap = remainingSeconds(for: other) ?? .infinity
            if gap <= collisionWindow(between: kind, and: other) {
                setRemaining(max(gap, collisionCooldown(between: kind, and: other)), for: other)
                deferredTurns[other, default: 0] += 1
            }
        }
        consumeOrReset(kind)
        deferredTurns.removeValue(forKey: kind)
        activeReminder = ActiveReminder(kind: kind, remainingSeconds: settings.configuration(for: kind).durationSeconds)
        return [.present(kind)]
    }

    @discardableResult
    public mutating func skipActive() -> [ReminderEvent] {
        finishActive()
    }

    /// Schedules the dismissed kind again after the specified active seconds.
    @discardableResult
    public mutating func snoozeActive(for seconds: TimeInterval = 5 * 60) -> [ReminderEvent] {
        guard let activeReminder else { return [] }
        let delay = seconds.isFinite ? max(1, seconds) : 5 * 60
        if settings.configuration(for: activeReminder.kind).enabled {
            remaining[activeReminder.kind] = delay
        } else {
            oneShotSnoozes[activeReminder.kind] = delay
        }
        self.activeReminder = nil
        return [.dismiss(activeReminder.kind)]
    }

    @discardableResult
    public mutating func finishActive() -> [ReminderEvent] {
        guard let activeReminder else { return [] }
        self.activeReminder = nil
        return [.dismiss(activeReminder.kind)]
    }

    /// Pausing dismisses any visible reminder and freezes all schedules.
    @discardableResult
    public mutating func pause() -> [ReminderEvent] {
        guard !isPaused else { return [] }
        isPaused = true
        return finishActive()
    }

    @discardableResult
    public mutating func resume() -> [ReminderEvent] {
        isPaused = false
        return []
    }

    /// Changing an interval or enabling a kind starts its new cycle now.
    @discardableResult
    public mutating func updateSettings(_ newSettings: ReminderSettings) -> [ReminderEvent] {
        let normalized = newSettings.normalized
        var events: [ReminderEvent] = []
        for kind in ReminderKind.allCases {
            let old = settings.configuration(for: kind)
            let new = normalized.configuration(for: kind)
            if old.enabled != new.enabled || old.intervalSeconds != new.intervalSeconds {
                remaining[kind] = new.intervalSeconds
            }
            if old.enabled != new.enabled {
                oneShotSnoozes.removeValue(forKey: kind)
                deferredTurns.removeValue(forKey: kind)
            }
            if old.enabled && !new.enabled, activeReminder?.kind == kind {
                events += finishActive()
            }
        }
        settings = normalized
        return events
    }

    private mutating func reset(_ kind: ReminderKind) {
        remaining[kind] = settings.configuration(for: kind).intervalSeconds
    }

    private func isScheduled(_ kind: ReminderKind) -> Bool {
        settings.configuration(for: kind).enabled || oneShotSnoozes[kind] != nil
    }

    private mutating func setRemaining(_ seconds: TimeInterval, for kind: ReminderKind) {
        if settings.configuration(for: kind).enabled {
            remaining[kind] = seconds
        } else if oneShotSnoozes[kind] != nil {
            oneShotSnoozes[kind] = seconds
        }
    }

    private mutating func consumeOrReset(_ kind: ReminderKind) {
        if settings.configuration(for: kind).enabled {
            reset(kind)
        } else {
            oneShotSnoozes.removeValue(forKey: kind)
        }
    }

    private func collisionWindow(between lhs: ReminderKind, and rhs: ReminderKind) -> TimeInterval {
        let shortestInterval = min(
            settings.configuration(for: lhs).intervalSeconds,
            settings.configuration(for: rhs).intervalSeconds
        )
        return min(120, shortestInterval * 0.25)
    }

    private func collisionCooldown(between lhs: ReminderKind, and rhs: ReminderKind) -> TimeInterval {
        let shortestInterval = min(
            settings.configuration(for: lhs).intervalSeconds,
            settings.configuration(for: rhs).intervalSeconds
        )
        return min(120, shortestInterval * 0.4)
    }
}
