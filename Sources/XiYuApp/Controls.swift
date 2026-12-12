import SwiftUI
import XiYuCore

struct StartButton: View {
    @ObservedObject var session: Session
    let kind: ReminderKind
    var compact = false

    var body: some View {
        Button { session.start(kind) } label: {
            if compact {
                Image(systemName: "play.fill").font(.system(size: 11)).frame(width: 24, height: 26)
            } else {
                Text(session.t.action(kind)).font(.system(size: 12, weight: .medium))
                    .padding(.horizontal, 10).frame(height: 28)
                    .background(Color.tide.opacity(0.085), in: Capsule())
            }
        }
        .buttonStyle(.plain).foregroundStyle(Color.accentSea)
        .disabled(session.away || session.engine.isPaused || session.engine.activeReminder != nil)
        .help(session.t.action(kind))
        .accessibilityLabel(kind == .water ? session.t("提醒喝水","Try water reminder") : session.t.action(kind))
        .accessibilityIdentifier("start.\(kind.rawValue)")
    }
}

struct ScheduleSwitch: View {
    @ObservedObject var session: Session
    let kind: ReminderKind
    var body: some View {
        Toggle(session.t("自动\(session.t.name(kind))", "\(session.t.name(kind)) reminders"), isOn: Binding(
            get: { session.engine.settings.configuration(for: kind).enabled },
            set: { value in session.configure(kind) { $0.enabled = value } }
        ))
        .labelsHidden().toggleStyle(.switch).controlSize(.small).tint(.tide)
        .accessibilityIdentifier("toggle.\(kind.rawValue)")
    }
}

struct PauseButton: View {
    @ObservedObject var session: Session
    var body: some View {
        let paused = session.engine.isPaused
        Button(action: session.togglePause) {
            Label(paused ? session.t("恢复提醒","Resume") : session.t("暂停提醒","Pause"), systemImage: paused ? "play.fill" : "pause.fill")
                .font(.system(size: 12, weight: .medium))
                .padding(.horizontal, 12).frame(height: 29)
                .background(Color.accentSea.opacity(0.10), in: Capsule())
        }
        .buttonStyle(.plain).foregroundStyle(Color.accentSea)
        .disabled(!session.enabled && !paused)
        .accessibilityIdentifier("pause")
    }
}

struct ValueField: View {
    let title: String
    let unit: String
    let value: Int
    let range: ClosedRange<Int>
    let change: (Int) -> Void
    @State private var input = ""
    @FocusState private var editing: Bool

    private func commit() {
        if let n = Int(input.trimmingCharacters(in: .whitespaces)) {
            let bounded = max(range.lowerBound, min(range.upperBound, n))
            input = String(bounded)
            if bounded != value { change(bounded) }
        } else { input = String(value) }
    }

    var body: some View {
        HStack(spacing: 3) {
            TextField(title, text: $input)
                .textFieldStyle(.plain).focused($editing)
                .onAppear { input = String(value) }
                .onChange(of: value) { input = String($0) }
                .onChange(of: editing) { if !$0 { commit() } }
                .onSubmit { commit(); editing = false }
                .onExitCommand { input = String(value); editing = false }
                .multilineTextAlignment(.center).font(.system(size: 14, weight: .medium).monospacedDigit())
                .frame(width: 40, height: 25)
                .background(Color(nsColor:.textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(editing ? Color.accentSea : Color.primary.opacity(0.16)))
                .accessibilityLabel(title + " " + unit)
            Stepper(title, value: Binding(get: { value }, set: { n in
                input = String(n)
                editing = false
                change(n)
            }), in: range)
            .labelsHidden().controlSize(.small)
            Text(unit).font(.system(size: 12)).foregroundStyle(.secondary)
        }
        .help("\(title)  \(range.lowerBound)–\(range.upperBound) \(unit)")
    }
}

private struct KindBadge: View {
    let kind: ReminderKind
    var size: CGFloat = 39
    var body: some View {
        Image(systemName: kind.symbol)
            .font(.system(size: size * 0.45, weight: .medium))
            .foregroundStyle(kind.tint).frame(width: size,height: size)
            .background(kind.tint.opacity(0.11),in: Circle())
            .accessibilityHidden(true)
    }
}

private struct NextTime: View {
    @ObservedObject var session: Session
    let kind: ReminderKind
    var body: some View {
        if session.engine.isOneShotSnoozed(for: kind) {
            Button(session.t("取消稍后","Cancel snooze")) { session.cancelSnooze(kind) }
                .buttonStyle(.plain).foregroundStyle(Color.accentSea)
        } else {
            Text(session.engine.remainingSeconds(for: kind)?.countdown ?? session.t("未开启","Off"))
                .monospacedDigit().foregroundStyle(.secondary)
        }
    }
}


struct PreferencesView: View {
    @ObservedObject var session: Session
    let hasNotch: Bool
    let expand: () -> Void
    @Environment(\.colorScheme) private var scheme
    private var t: AppLanguage { session.t }

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .leading) {
                Seascape(night: scheme == .dark)
                LinearGradient(colors: [scheme == .dark ? Color(rgb:0x112E35) : Color(rgb:0xE2F1EA),
                                        (scheme == .dark ? Color(rgb:0x112E35) : Color(rgb:0xE2F1EA)).opacity(0.87), .clear],
                               startPoint:.leading,endPoint:UnitPoint(x:0.71,y:0.5))
                VStack(alignment:.leading,spacing:7) {
                    HStack {
                        Text(t.app).font(.system(size:32,weight:.semibold,design:.serif)).tracking(t.chinese ? 3 : -0.8)
                        if session.quick {
                            Text(t("临时体验","Preview")).font(.caption).padding(.horizontal,8).padding(.vertical,4)
                                .background(.primary.opacity(0.08),in:Capsule())
                        }
                    }
                    Text(session.summary).font(.system(size:14,weight:.medium)).monospacedDigit()
                }.padding(.leading,28).padding(.top,14)
                    .foregroundStyle(scheme == .dark ? .white : Color.ink)
                if session.preferences.companion {
                    Companion(pose:session.lastLog == nil ? .idle : .blink)
                        .frame(width:110).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.bottomTrailing)
                        .padding(.trailing,17)
                }
            }.frame(height:125)
            HStack(spacing:5) {
                ForEach(AppPage.allCases,id:\.self) { page in
                    let selected = session.page == page
                    Button { session.page = page } label: {
                        Label(page.title(t),systemImage:page.symbol)
                            .font(.system(size:13,weight:selected ? .semibold : .regular))
                            .padding(.horizontal,13).frame(height:31)
                            .background(selected ? Color.accentSea.opacity(0.11) : .clear,in:Capsule())
                    }.buttonStyle(.plain).foregroundStyle(selected ? Color.accentSea : .secondary)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .accessibilityIdentifier("tab." + page.rawValue)
                }
                Spacer()
                PauseButton(session:session)
            }.padding(.horizontal,24).frame(height:60)
            Group {
                switch session.page {
                case .reminders: reminders
                case .journal:
                    Reports(journal:session.journal, t:t, ounces:session.preferences.ounces,
                            today:session.today.interval.start, remove:session.removeEntry).equatable()
                case .preferences: OptionsView(session:session)
                }
            }.frame(width:620,height:350,alignment:.top)
            HStack {
                if session.storageError {
                    Label(t("无法保存记录，请检查本机文件。","Can't save activity. Check the local file."),systemImage:"exclamationmark.triangle")
                        .foregroundStyle(.orange)
                } else if let id = session.lastLog {
                    Label(session.feedbackText,systemImage:"checkmark.circle.fill").foregroundStyle(Color.accentSea)
                    Button(t("撤销","Undo")) { session.removeEntry(id) }.buttonStyle(.link)
                } else {
                    Button(action:expand) {
                        Label(hasNotch ? t("展开刘海概览","Open notch overview") : t("展开菜单栏概览","Open menu bar overview"),
                              systemImage: hasNotch ? "macbook" : "water.waves")
                    }.buttonStyle(.plain).foregroundStyle(Color.accentSea).accessibilityIdentifier("overview")
                }
                Spacer()
                Button(t("退出息屿","Quit Daycove")) { NSApp.terminate(nil) }
                    .buttonStyle(.plain).accessibilityIdentifier("quit")
            }.font(.system(size:12)).foregroundStyle(.secondary).padding(.horizontal,30).frame(height:47)
        }.frame(width:676,height:582)
            .background(scheme == .dark ? Color(nsColor:.windowBackgroundColor) : Color.paper)
            .tint(Color.accentSea).environment(\.locale,t.locale).ignoresSafeArea()
    }

    private var reminders: some View {
        VStack(spacing:13) {
            VStack(spacing:0) {
                ForEach(ReminderKind.allCases) { kind in
                    if kind != .water { Divider().padding(.leading,72) }
                    row(kind)
                }
            }.panelBackground()
            HStack(spacing:10) {
                Text(t("今天已记录","Today")).fontWeight(.medium)
                Spacer()
                ForEach(ReminderKind.allCases) { kind in
                    LogButton(session:session,kind:kind)
                }
            }.padding(.horizontal,16).frame(height:62).panelBackground()
            Text(t("点 ＋ 记录一次。每次喝水记 \(session.glass)，可在偏好设置里调整。",
                   "Use + to log a break or \(session.glass) of water. Change your glass size in Settings."))
                .font(.caption).foregroundStyle(.secondary)
        }
    }
    private func row(_ kind: ReminderKind) -> some View {
        let config = session.engine.settings.configuration(for:kind)
        let unit = session.quick ? 1.0 : 60.0
        let maxSeconds = kind == .water ? 30 : 900
        return HStack(spacing:0) {
            KindBadge(kind:kind)
            VStack(alignment:.leading,spacing:5) {
                Text(t.name(kind)).font(.system(size:14,weight:.semibold))
                NextTime(session:session,kind:kind).font(.system(size:11))
            }.padding(.leading,11).frame(width:112,alignment:.leading)
            VStack(alignment:.leading,spacing:5) {
                Text(t("间隔","Every")).font(.system(size:11)).foregroundStyle(.secondary)
                ValueField(title:t.name(kind)+t("间隔"," interval"),unit:session.quick ? t("秒","sec") : t("分钟","min"),
                           value:Int(config.intervalSeconds / unit),range:1...480) { n in
                    session.configure(kind) { $0.intervalSeconds = Double(n)*unit }
                }
            }.frame(width:115,alignment:.leading)
            VStack(alignment:.leading,spacing:5) {
                Text(kind == .water ? t("显示时长","Show for") : t("休息时长","Break length")).font(.system(size:11)).foregroundStyle(.secondary)
                ValueField(title:t.name(kind)+t("时长"," duration"),unit:t("秒","sec"),
                           value:Int(config.durationSeconds),range:1...maxSeconds) { n in
                    session.configure(kind) { $0.durationSeconds = Double(n) }
                }
            }.frame(width:105,alignment:.leading)
            Spacer()
            StartButton(session:session,kind:kind)
            ScheduleSwitch(session:session,kind:kind).padding(.leading,17)
        }.padding(.horizontal,18).frame(height:78)
    }
}

private struct LogButton: View {
    @ObservedObject var session: Session
    let kind: ReminderKind
    var compact = false
    var body: some View {
        let t = session.t
        let count = session.today.count(kind:kind,outcome:.confirmed)
        let amount = t.volume(session.today.waterMilliliters,ounces:session.preferences.ounces)
        let name = kind == .water ? session.glass : t.name(kind)
        Button { session.log(kind) } label: {
            HStack(spacing:6) {
                Image(systemName:kind.symbol)
                Text(kind == .water ? amount : (compact ? "\(count)" : "\(t.name(kind)) \(count)"))
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
                Image(systemName:"plus.circle").font(.system(size:13,weight:.medium))
            }.font(.system(size:12,weight:.medium)).padding(.horizontal,compact ? 6 : 11)
                .frame(height:31).background(kind.tint.opacity(0.11),in:Capsule())
        }.buttonStyle(.plain).foregroundStyle(kind.tint)
            .accessibilityLabel(t("记录","Log ") + name).accessibilityIdentifier("log.\(kind.rawValue)")
            .help(t("记录","Log ") + name).disabled(session.engine.activeReminder != nil)
    }
}

struct Overview: View {
    @ObservedObject var session: Session
    let preferences: () -> Void
    var body: some View {
        let t = session.t
        VStack(spacing:0) {
            HStack {
                if session.preferences.companion { Companion(pose:.peek).frame(width:50) }
                VStack(alignment:.leading,spacing:4) {
                    Text(t.app).font(.system(size:19,weight:.semibold,design:.serif))
                    Text(session.summary).font(.system(size:12)).monospacedDigit().lineLimit(2)
                }
                Spacer()
                PauseButton(session:session)
            }.padding(.horizontal,16).frame(height:83).background(Color.accentSea.opacity(0.09))
            VStack(spacing:0) {
                ForEach(ReminderKind.allCases) { kind in
                    HStack(spacing:10) {
                        KindBadge(kind:kind,size:30)
                        Text(t.name(kind)).fontWeight(.medium)
                        Spacer()
                        NextTime(session:session,kind:kind).font(.caption)
                        StartButton(session:session,kind:kind,compact:true)
                        ScheduleSwitch(session:session,kind:kind)
                    }.frame(height:46)
                }
                Divider().padding(.top,6)
                HStack(spacing:7) {
                    if let id = session.lastLog {
                        Button(t("撤销","Undo")) { session.removeEntry(id) }
                            .buttonStyle(.plain).foregroundStyle(Color.accentSea).font(.caption)
                    } else { Text(t("今天","Today")).font(.caption) }
                    Spacer()
                    ForEach(ReminderKind.allCases) { kind in
                        LogButton(session:session,kind:kind,compact:true)
                    }
                }.frame(height:51)
                Divider()
                HStack {
                    Button { session.page = .reminders; preferences() } label: {
                        Label(t("提醒设置","Reminders"),systemImage:"slider.horizontal.3")
                    }.accessibilityIdentifier("preferences")
                    Spacer()
                    Button { session.page = .journal; preferences() } label: {
                        Label(t("健康回顾","Activity"),systemImage:"chart.bar")
                    }
                    Spacer()
                    Button(t("退出","Quit")) { NSApp.terminate(nil) }
                }.buttonStyle(.plain).font(.system(size:12)).padding(.vertical,14)
            }.padding(.horizontal,18).padding(.top,5)
        }
        .frame(width:366).background(Color(nsColor:.windowBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius:18,style:.continuous)).environment(\.locale,t.locale)
    }
}

extension View {
    func panelBackground() -> some View {
        background(Color(nsColor:.controlBackgroundColor),in:RoundedRectangle(cornerRadius:15))
            .overlay(RoundedRectangle(cornerRadius:15).stroke(.primary.opacity(0.07)))
    }
}
