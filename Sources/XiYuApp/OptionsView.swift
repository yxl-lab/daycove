import SwiftUI

struct OptionsView: View {
    @ObservedObject var session: Session
    @State private var clearing = false
    private var t: AppLanguage { session.t }

    var body: some View {
        VStack(spacing:10) {
            VStack(spacing:0) {
                line("globe",t("语言","Language")) {
                    Picker(t("语言","Language"),selection:$session.preferences.language) {
                        Text(t("跟随系统","System")).tag(AppLanguage.automatic)
                        Text("简体中文").tag(AppLanguage.simplified)
                        Text("English").tag(AppLanguage.english)
                    }.labelsHidden().pickerStyle(.segmented).frame(width:312).accessibilityIdentifier("language")
                }
                Divider()
                line("sun.max",t("外观","Appearance")) {
                    Picker(t("外观","Appearance"),selection:$session.preferences.companion) {
                        Text(t("极简模式","Minimal")).tag(false)
                        Text(t("陪伴模式","Companion")).tag(true)
                    }.labelsHidden().pickerStyle(.segmented).frame(width:312).accessibilityIdentifier("appearance")
                }
                Divider()
                line("drop",t("每次记录水量","Water per log")) {
                    let oz = session.preferences.ounces
                    let ml = session.preferences.glassML
                    ValueField(title:t("每杯水量","Glass size"),unit:oz ? "fl oz" : "mL",
                               value:oz ? max(1,Int((Double(ml)/29.57353).rounded())) : ml,range:oz ? 1...50 : 1...1500) { value in
                        session.preferences.glassML = oz ? Int((Double(value)*29.57353).rounded()) : value
                    }.id(oz)
                    Picker(t("单位","Units"),selection:$session.preferences.ounces) {
                        Text("mL").tag(false)
                        Text(t("美制液盎司","US fl oz")).tag(true)
                    }.labelsHidden().pickerStyle(.segmented).frame(width:182)
                }
                Divider()
                line("figure.flexibility",t("活动方式","Movement prompts")) {
                    Picker(t("活动方式","Movement prompts"),selection:$session.preferences.seated) {
                        Text(t("站立与走动","Standing")).tag(false)
                        Text(t("坐姿舒展","Seated")).tag(true)
                    }.labelsHidden().pickerStyle(.segmented).frame(width:312)
                }
                Divider()
                line("clock",t("限定提醒时段","Reminder hours")) {
                    if session.preferences.useHours {
                        if session.preferences.start == session.preferences.end { Text(t("全天","All day")).font(.caption) }
                        hourPicker($session.preferences.start,t("开始","Start"))
                        Text("–")
                        hourPicker($session.preferences.end,t("结束","End"))
                    } else { Text(t("全天可提醒","Any time")).foregroundStyle(.secondary) }
                    Toggle(t("限定提醒时段","Limit reminders to these hours"),isOn:$session.preferences.useHours)
                        .toggleStyle(.switch).labelsHidden().controlSize(.small)
                }
            }.padding(.horizontal,18).panelBackground()
            HStack {
                Label(session.quick ? t("临时体验不会保存记录或设置。","Preview settings and logs disappear on quit.")
                      : t("设置和记录仅保存在这台 Mac 上。","Settings and activity stay on this Mac."),
                      systemImage:"lock").font(.system(size:12)).foregroundStyle(.secondary)
                Spacer()
                Button(t("清空记录…","Clear history…")) { clearing = true }
                    .disabled(session.journal.entries.isEmpty)
                    .confirmationDialog(t("清空所有健康记录？","Clear all activity?"),isPresented:$clearing) {
                        Button(t("清空记录","Clear history"),role:.destructive,action:session.clearHistory)
                        Button(t("取消","Cancel"),role:.cancel) {}
                    } message: {
                        Text(t("此操作无法撤销，提醒设置会保留。","This can't be undone. Your reminder settings will be kept."))
                    }
            }.padding(.horizontal,12).frame(height:48)
        }
    }

    private func line<Content: View>(_ icon: String, _ name: String,
                                     @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing:12) {
            Image(systemName:icon).frame(width:20).foregroundStyle(Color.accentSea)
            Text(name).fontWeight(.medium)
            Spacer()
            content()
        }.frame(height:53)
    }

    private func hourPicker(_ hour: Binding<Int>, _ label: String) -> some View {
        Picker(label,selection:hour) {
            ForEach(0..<24,id:\.self) { n in
                Text(t.time(Calendar.current.date(bySettingHour:n,minute:0,second:0,of:Date()) ?? Date())).tag(n)
            }
        }.labelsHidden().frame(width:104)
    }
}
