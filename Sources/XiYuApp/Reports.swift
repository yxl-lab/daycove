import SwiftUI
import XiYuCore

/// A local, descriptive record of actions. It deliberately has no targets or score.
struct Reports: View {
    @ObservedObject var session: Session
    @State private var period: JournalPeriod = .day
    @State private var anchor = Date()

    private var t: AppLanguage { session.t }
    private var calendar: Calendar { .autoupdatingCurrent }

    private struct Snapshot {
        let current: JournalSummary
        let previous: JournalSummary
        let trend: [JournalSummary]
        let entries: [JournalEntry]
        let timedRestSeconds: [ReminderKind: Int]
    }

    private func snapshot() -> Snapshot {
        let trend = session.journal.trend(period: period, endingAt: anchor,
                                          count: period == .day ? 7 : 6, calendar: calendar)
        let current = trend[trend.count - 1]
        let previous = trend[trend.count - 2]
        let entries = session.journal.entries
            .filter { current.interval.start <= $0.at && $0.at < current.interval.end }
            .sorted { $0.at > $1.at }
        var timedRestSeconds: [ReminderKind: Int] = [:]
        for entry in entries where entry.outcome == .completed && entry.kind != .water {
            timedRestSeconds[entry.kind, default: 0] += entry.durationSeconds ?? 0
        }
        return Snapshot(current: current, previous: previous, trend: trend,
                        entries: entries, timedRestSeconds: timedRestSeconds)
    }

    var body: some View {
        let data = snapshot()
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                heading
                periodControls(data.current)
                summaryCards(data)
                outcomeStrip(data.current)
                trendCard(data.trend)
                recordsCard(data.entries)
            }
            .padding(.horizontal, 20)
            .padding(.top, 17)
            .padding(.bottom, 24)
        }
        .frame(width: 620, height: 350)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var heading: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 3) {
                Text(t("健康回顾", "Activity"))
                    .font(.system(size: 21, weight: .semibold, design: .rounded))
                    .foregroundStyle(.primary)
                Text(t("只记录真实发生的喝水与休息", "A gentle record of water and breaks"))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(t("仅存于这台 Mac", "Stored only on this Mac"))
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 9).padding(.vertical, 5)
                .background(Color(nsColor: .controlBackgroundColor), in: Capsule())
        }
    }

    private func periodControls(_ current: JournalSummary) -> some View {
        HStack(spacing: 10) {
            Picker(t("查看时段", "Period"), selection: $period) {
                Text(t("日", "Day")).tag(JournalPeriod.day)
                Text(t("周", "Week")).tag(JournalPeriod.week)
                Text(t("月", "Month")).tag(JournalPeriod.month)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 184)
            .accessibilityIdentifier("report.period")
            Spacer(minLength: 4)
            Button { move(-1, from: current) } label: {
                Image(systemName: "chevron.left")
                    .frame(width: 24, height: 24)
            }
            .help(t("上一时段", "Previous period"))
            .accessibilityLabel(t("上一时段", "Previous period"))
            .accessibilityIdentifier("report.previous")
            Text(periodLabel(current.interval))
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.primary)
                .frame(minWidth: 140)
                .lineLimit(1)
            Button { move(1, from: current) } label: {
                Image(systemName: "chevron.right")
                    .frame(width: 24, height: 24)
            }
            .disabled(!canMoveForward(from: current))
            .help(t("下一时段", "Next period"))
            .accessibilityLabel(t("下一时段", "Next period"))
            .accessibilityIdentifier("report.next")
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.tide)
        .padding(.horizontal, 2)
    }

    private func summaryCards(_ data: Snapshot) -> some View {
        HStack(spacing: 9) {
            metricCard(kind: .water, title: t("已记录喝水", "Water logged"),
                       value: t.volume(data.current.waterMilliliters, ounces: session.preferences.ounces),
                       detail: t("确认 \(confirmedCount(.water, in: data.current)) 次",
                                 "\(confirmedCount(.water, in: data.current)) \(confirmedCount(.water, in: data.current) == 1 ? "drink" : "drinks") logged"),
                       comparison: deltaText(data.current.waterMilliliters - data.previous.waterMilliliters,
                                             unit: session.preferences.ounces ? t(" 美制液盎司", " fl oz") : " mL",
                                             isWater: true))
            metricCard(kind: .eyes, title: t("护眼休息", "Eye rests"),
                       value: breakCountText(confirmedCount(.eyes, in: data.current)),
                       detail: timedDetail(.eyes, data: data),
                       comparison: countComparison(.eyes, data: data))
            metricCard(kind: .stretch, title: t("起身活动", "Movement"),
                       value: breakCountText(confirmedCount(.stretch, in: data.current)),
                       detail: timedDetail(.stretch, data: data),
                       comparison: countComparison(.stretch, data: data))
        }
    }

    private func metricCard(kind: ReminderKind, title: String, value: String,
                            detail: String, comparison: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: kind.symbol).foregroundStyle(kind.tint)
                Text(title).foregroundStyle(.secondary)
            }
            .font(.system(size: 11, weight: .medium))
            Text(value)
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundStyle(.primary)
                .lineLimit(1).minimumScaleFactor(0.8)
            Text(detail)
                .font(.system(size: 11)).foregroundStyle(.secondary)
                .lineLimit(2)
                .frame(height: 27, alignment: .topLeading)
            Text(comparison)
                .font(.system(size: 10)).foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: 105, alignment: .leading)
        .padding(11)
        .background(Color(nsColor: .controlBackgroundColor),
                    in: RoundedRectangle(cornerRadius: 13, style: .continuous))
    }

    private func outcomeStrip(_ current: JournalSummary) -> some View {
        HStack(spacing: 10) {
            ForEach(JournalOutcome.allCases, id: \.self) { outcome in
                HStack(spacing: 4) {
                    Circle().fill(outcomeColor(outcome)).frame(width: 5, height: 5)
                    Text(t.outcome(outcome))
                    Text("\(outcomeCount(outcome, in: current))")
                        .fontWeight(.semibold).monospacedDigit()
                }
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 3)
        .accessibilityElement(children: .combine)
    }

    private func trendCard(_ trend: [JournalSummary]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(t("最近的记录", "Recent activity"))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                Spacer()
                legend(.water)
                legend(.eyes)
                legend(.stretch)
            }
            let tallest = max(1, trend.flatMap { item in
                ReminderKind.allCases.map { confirmedCount($0, in: item) }
            }.max() ?? 1)
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(Array(trend.enumerated()), id: \.offset) { pair in
                    let item = pair.element
                    VStack(spacing: 5) {
                        HStack(alignment: .bottom, spacing: 3) {
                            ForEach(ReminderKind.allCases) { kind in
                                let value = confirmedCount(kind, in: item)
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(kind.tint.opacity(value == 0 ? 0.15 : 0.83))
                                    .frame(width: 10, height: CGFloat(max(3, value * 52 / tallest)))
                                    .accessibilityLabel("\(t.name(kind)) \(value)")
                            }
                        }
                        .frame(height: 54, alignment: .bottom)
                        Text(shortLabel(item.interval))
                            .font(.system(size: 9)).foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            Text(t("你主动确认的喝水与休息", "Water and breaks you logged"))
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        }
        .padding(13)
        .background(Color(nsColor: .controlBackgroundColor),
                    in: RoundedRectangle(cornerRadius: 13, style: .continuous))
    }

    private func legend(_ kind: ReminderKind) -> some View {
        HStack(spacing: 3) {
            Circle().fill(kind.tint).frame(width: 5, height: 5)
            Text(t.name(kind))
        }
        .font(.system(size: 10))
        .foregroundStyle(.secondary)
    }

    private func recordsCard(_ entries: [JournalEntry]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(t("记录详情", "Record details"))
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Text(t("\(entries.count) 条", "\(entries.count) \(entries.count == 1 ? "entry" : "entries")"))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            .padding(.bottom, 9)
            if entries.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "leaf")
                        .foregroundStyle(Color.tide)
                    Text(t("这段时间还没有记录。喝水或休息后，可以在这里回顾。",
                           "Nothing recorded here yet. Log a drink or take a break to begin."))
                        .foregroundStyle(.secondary)
                }
                .font(.system(size: 11))
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            } else {
                ForEach(entries) { entry in
                    if entry.id != entries.first?.id { Divider().padding(.leading, 36) }
                    recordRow(entry)
                }
            }
        }
        .padding(13)
        .background(Color(nsColor: .controlBackgroundColor),
                    in: RoundedRectangle(cornerRadius: 13, style: .continuous))
    }

    private func recordRow(_ entry: JournalEntry) -> some View {
        HStack(spacing: 9) {
            Image(systemName: entry.kind.symbol)
                .font(.system(size: 12))
                .foregroundStyle(entry.kind.tint)
                .frame(width: 25, height: 25)
                .background(entry.kind.tint.opacity(0.1), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(t.name(entry.kind)).fontWeight(.medium).foregroundStyle(.primary)
                    Text("·").foregroundStyle(.tertiary)
                    Text(t.outcome(entry.outcome)).foregroundStyle(outcomeColor(entry.outcome))
                }
                HStack(spacing: 6) {
                    Text(entry.source == .manual ? t("手动记录", "Added manually") : t("提醒记录", "Reminder"))
                    if let amount = entry.waterMilliliters {
                        Text("· " + t.volume(amount, ounces: session.preferences.ounces))
                    }
                    if let seconds = entry.durationSeconds {
                        Text("· " + durationText(seconds))
                    }
                }
                .font(.system(size: 10)).foregroundStyle(.secondary)
            }
            .font(.system(size: 11))
            Spacer(minLength: 5)
            Text(entryTime(entry.at))
                .font(.system(size: 10)).foregroundStyle(.secondary)
            Button { session.removeEntry(entry.id) } label: {
                Image(systemName: "trash")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .help(t("删除这条记录", "Delete this record"))
            .accessibilityLabel(t("删除\(t.name(entry.kind))记录", "Delete \(t.name(entry.kind)) record"))
            .accessibilityIdentifier("report.delete.\(entry.id.uuidString)")
        }
        .frame(height: 41)
    }

    private func move(_ offset: Int, from current: JournalSummary) {
        guard let newDate = calendar.date(byAdding: period.calendarComponent, value: offset,
                                          to: current.interval.start) else { return }
        anchor = newDate
    }

    private func canMoveForward(from report: JournalSummary) -> Bool {
        guard let current = calendar.dateInterval(of: period.calendarComponent, for: Date()) else { return false }
        return report.interval.start < current.start
    }

    private func confirmedCount(_ kind: ReminderKind, in item: JournalSummary) -> Int {
        item.count(kind: kind, outcome: .confirmed)
    }

    private func outcomeCount(_ outcome: JournalOutcome, in item: JournalSummary) -> Int {
        ReminderKind.allCases.reduce(0) { $0 + item.count(kind: $1, outcome: outcome) }
    }

    private func breakCountText(_ count: Int) -> String {
        t("确认 \(count) 次", "\(count) \(count == 1 ? "break" : "breaks") logged")
    }

    private func timedDetail(_ kind: ReminderKind, data: Snapshot) -> String {
        let count = data.current.count(kind: kind, outcome: .completed)
        let duration = durationText(data.timedRestSeconds[kind, default: 0])
        return t("计时结束 \(count) 次\n计时休息 \(duration)",
                 "Timer ended: \(count)\nTimed rest: \(duration)")
    }

    private func countComparison(_ kind: ReminderKind, data: Snapshot) -> String {
        let change = confirmedCount(kind, in: data.current) - confirmedCount(kind, in: data.previous)
        return deltaText(change, unit: t(" 次", change == 1 || change == -1 ? " break" : " breaks"))
    }

    private func deltaText(_ change: Int, unit: String, isWater: Bool = false) -> String {
        let value: String
        if isWater && session.preferences.ounces {
            value = t.volume(abs(change), ounces: true)
        } else {
            value = "\(abs(change))\(unit)"
        }
        if change == 0 { return t("与上期相同", "Same as previous period") }
        let sign = change > 0 ? "+" : "−"
        return t("较上期 \(sign)\(value)", "\(sign)\(value) vs previous period")
    }

    private func durationText(_ seconds: Int) -> String {
        let minutes = seconds / 60
        let rest = seconds % 60
        if minutes == 0 { return t("\(rest) 秒", "\(rest) sec") }
        if rest == 0 { return t("\(minutes) 分钟", "\(minutes) min") }
        return t("\(minutes) 分 \(rest) 秒", "\(minutes) min \(rest) sec")
    }

    private func periodLabel(_ interval: DateInterval) -> String {
        let start = interval.start.formatted(.dateTime.locale(t.locale).year().month(.abbreviated).day())
        switch period {
        case .day: return start
        case .week:
            let last = interval.end.addingTimeInterval(-1)
                .formatted(.dateTime.locale(t.locale).month(.abbreviated).day())
            return "\(start) – \(last)"
        case .month:
            return interval.start.formatted(.dateTime.locale(t.locale).year().month(.wide))
        }
    }

    private func shortLabel(_ interval: DateInterval) -> String {
        switch period {
        case .day:
            return interval.start.formatted(.dateTime.locale(t.locale).day())
        case .week:
            return interval.start.formatted(.dateTime.locale(t.locale).month(.abbreviated).day())
        case .month:
            return interval.start.formatted(.dateTime.locale(t.locale).month(.abbreviated))
        }
    }

    private func entryTime(_ date: Date) -> String {
        if period == .day { return t.time(date) }
        let day = date.formatted(.dateTime.locale(t.locale).month(.abbreviated).day())
        return "\(day)  \(t.time(date))"
    }

    private func outcomeColor(_ outcome: JournalOutcome) -> Color {
        switch outcome {
        case .confirmed: .tide
        case .completed: .primary
        case .snoozed: .orange
        case .skipped: .secondary
        }
    }
}
