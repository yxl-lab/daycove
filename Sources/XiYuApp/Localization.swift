import SwiftUI
import XiYuCore

enum AppLanguage: String, Codable, CaseIterable {
    case automatic, simplified, english

    var chinese: Bool {
        switch self {
        case .automatic:
            return Bundle.preferredLocalizations(from: ["en", "zh-Hans"],
                forPreferences: Locale.preferredLanguages).first == "zh-Hans"
        case .simplified: return true
        case .english: return false
        }
    }
    var locale: Locale {
        let region = Locale.autoupdatingCurrent.region?.identifier ?? (chinese ? "CN" : "US")
        return Locale(identifier: (chinese ? "zh_Hans_" : "en_") + region)
    }
    func callAsFunction(_ zh: String, _ en: String) -> String { chinese ? zh : en }

    var app: String { self("息屿", "Daycove") }
    func name(_ kind: ReminderKind) -> String {
        switch kind {
        case .water: return self("喝水", "Water")
        case .eyes: return self("护眼", "Eye rest")
        case .stretch: return self("起身活动", "Movement")
        }
    }
    func action(_ kind: ReminderKind) -> String {
        switch kind {
        case .water: return self("提醒喝水", "Try reminder")
        case .eyes: return self("立即休息", "Rest eyes")
        case .stretch: return self("开始伸展", "Stretch now")
        }
    }

    func time(_ date: Date) -> String {
        if chinese {
            let parts = Calendar.autoupdatingCurrent.dateComponents([.hour, .minute], from: date)
            return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
        }
        return date.formatted(.dateTime.locale(locale).hour().minute())
    }

    func volume(_ milliliters: Int, ounces: Bool) -> String {
        guard ounces else { return "\(milliliters) mL" }
        let amount = Double(milliliters) / 29.5735295625
        let text = amount.formatted(.number.locale(locale).precision(.fractionLength(0...1)))
        return text + self(" 美制液盎司"," fl oz")
    }
    func outcome(_ value: JournalOutcome) -> String {
        switch value {
        case .confirmed: return self("已确认", "Logged")
        case .completed: return self("计时结束", "Timer ended")
        case .skipped: return self("已跳过", "Skipped")
        case .snoozed: return self("已推迟", "Snoozed")
        }
    }
}

enum AppPage: String, CaseIterable {
    case reminders, journal, preferences
    func title(_ t: AppLanguage) -> String {
        switch self {
        case .reminders: return t("提醒安排", "Reminders")
        case .journal: return t("健康回顾", "Activity")
        case .preferences: return t("偏好设置", "Settings")
        }
    }
    var symbol: String {
        switch self {
        case .reminders: return "bell"
        case .journal: return "chart.bar"
        case .preferences: return "slider.horizontal.3"
        }
    }
}

struct Preferences: Codable, Equatable {
    var language: AppLanguage = .automatic
    var companion = false
    var ounces = Locale.autoupdatingCurrent.region?.identifier == "US"
    var glassML = Locale.autoupdatingCurrent.region?.identifier == "US" ? 237 : 250
    var seated = false
    var useHours = false
    var start = 9
    var end = 18
    func isQuiet(at date: Date, calendar: Calendar = .autoupdatingCurrent) -> Bool {
        if !useHours || start == end { return false }
        let h = calendar.component(.hour, from: date)
        return start < end ? h < start || h >= end : h < start && h >= end
    }
}
