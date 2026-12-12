import SwiftUI
import XiYuCore

struct NotchHandle: View {
    @ObservedObject var session: Session
    let expand: () -> Void
    @State private var hovering = false
    var body: some View {
        let t = session.t
        Button(action: expand) {
            HStack(spacing: 5) {
                if session.preferences.companion {
                    Companion(pose:.peek).frame(width:34,height:28)
                } else {
                    Image(systemName:session.engine.isPaused ? "pause.fill" : session.upcoming?.0.symbol ?? "water.waves")
                        .foregroundStyle(Color(rgb:0x99E2CC))
                }
                Text(session.engine.isPaused ? t("暂停","Paused") :
                        session.quiet ? t("免打扰","Quiet") : session.upcoming?.1.countdown ?? t.app)
                    .foregroundStyle(.white).monospacedDigit()
                if hovering { Image(systemName:"chevron.down").foregroundStyle(.white) }
            }.font(.system(size:11,weight:.medium))
                .frame(width:112,height:23).background(.black,in:Capsule())
                .background(alignment:.top) { Color.black.frame(height:9) }
                .contentShape(Rectangle())
        }.buttonStyle(.plain).onHover { hovering = $0 }
            .accessibilityLabel(t("展开息屿","Open Daycove")).help(session.summary)
    }
}

struct WaterView: View {
    @ObservedObject var session: Session
    var body: some View {
        let t = session.t
        HStack(spacing:11) {
            if session.preferences.companion {
                Companion(pose:.sip).frame(width:49,height:44)
            } else { Image(systemName:"drop.fill").font(.system(size:17)).foregroundStyle(Color(rgb:0x95DFEB)) }
            Text(t("喝口水吧","Time for a sip?")).font(.system(size:14,weight:.medium))
            Text(session.engine.activeReminder?.remainingSeconds.countdown ?? "00:00")
                .font(.caption.monospacedDigit()).foregroundStyle(.white.opacity(0.72))
            Button(t("记录 ","Log ") + session.glass,action:session.confirm)
                .padding(.horizontal,10).padding(.vertical,6).background(.white.opacity(0.15),in:Capsule())
                .accessibilityIdentifier("done")
            Button(action:session.skip) { Image(systemName:"xmark").padding(4) }
                .accessibilityLabel(t("跳过本次","Skip")).accessibilityIdentifier("skip")
        }.buttonStyle(.plain).padding(.horizontal,16).frame(height:54).foregroundStyle(.white)
            .background(Color(rgb:0x102B32),in:Capsule())
    }
}

struct BreakView: View {
    @ObservedObject var session: Session
    let kind: ReminderKind
    private var t: AppLanguage { session.t }
    private var seconds: TimeInterval { session.engine.activeReminder?.remainingSeconds ?? 0 }
    private var fraction: Double {
        min(1,max(0,seconds / session.engine.settings.configuration(for:kind).durationSeconds))
    }
    private var prompt: String {
        if kind == .eyes { return t("把目光移开屏幕，看看远处的风景","Rest your gaze on something far away.") }
        if session.preferences.seated {
            if fraction > 0.66 { return t("坐稳，轻轻放松双肩","Sit comfortably and let your shoulders drop.") }
            if fraction > 0.33 { return t("慢慢张开手指，再放松","Spread your fingers gently, then relax your hands.") }
            return t("让双手自然垂下，放松手腕","Let your arms hang loosely. Relax your wrists.")
        }
        if fraction > 0.66 { return t("慢慢站起来，舒展一下双臂","Stand up slowly and stretch your arms.") }
        if fraction > 0.33 { return t("轻轻向后绕肩，动作以舒适为度","Gently roll your shoulders back.") }
        return t("走几步，放松手腕和脚踝","Take a few steps. Let your arms swing freely.")
    }
    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.height < 640
            ZStack {
                Seascape(night:true)
                RadialGradient(colors:[Color(rgb:0x09292C).opacity(0.72),.clear],
                               center:.center,startRadius:5,endRadius:geo.size.width*0.48)
                if session.preferences.companion {
                    Companion(pose:kind == .eyes ? .lookout : .stretch)
                        .frame(width:min(geo.size.width*0.18,215))
                        .position(x:geo.size.width*0.16,y:geo.size.height*0.82)
                }
                VStack(spacing: compact ? 14 : 25) {
                    Label(kind == .eyes ? t("护眼休息","Rest your eyes") : t("活动一下","Time to move"),
                          systemImage:kind.symbol)
                        .font(.system(size:17,weight:.medium)).foregroundStyle(Color(rgb:0xAAE6CE))
                    ZStack {
                        Circle().stroke(.white.opacity(0.15),lineWidth:4)
                        Circle().trim(from:0,to:fraction)
                            .stroke(Color(rgb:0xA3E5CF),style:StrokeStyle(lineWidth:4,lineCap:.round))
                            .rotationEffect(.degrees(-90))
                        Text(seconds.countdown).font(.system(size:compact ? 38 : 54,weight:.light,design:.rounded))
                            .monospacedDigit().accessibilityLabel(t("还剩 \(Int(ceil(seconds))) 秒","\(Int(ceil(seconds))) seconds left"))
                    }.frame(width:compact ? 155 : 226,height:compact ? 155 : 226)
                    Text(prompt).font(.system(size:compact ? 21 : 26,weight:.medium))
                        .multilineTextAlignment(.center).frame(maxWidth: min(620, geo.size.width * 0.48))
                        .padding(.horizontal,20).shadow(color:.black.opacity(0.45),radius:4)
                    HStack(spacing:14) {
                        Button(action:session.confirm) {
                            Text(t("已完成","Done")).padding(.horizontal,23).frame(height:39)
                                .background(Color(rgb:0xA3E5CF),in:Capsule()).foregroundStyle(Color.ink)
                        }.accessibilityIdentifier("done")
                        Button(action:session.snooze) {
                            Text(session.quick ? t("5 秒后提醒","Snooze 5 sec") : t("5 分钟后提醒","Snooze 5 min"))
                                .padding(.horizontal,20).frame(height:39).background(.white.opacity(0.15),in:Capsule())
                        }.accessibilityIdentifier("snooze")
                        Button(action:session.skip) {
                            Text(t("跳过本次","Skip")).padding(.horizontal,20).frame(height:39)
                                .overlay(Capsule().stroke(.white.opacity(0.42)))
                        }.keyboardShortcut(.cancelAction).accessibilityIdentifier("skip")
                    }.buttonStyle(.plain).font(.system(size:14,weight:.medium)).padding(.top,compact ? 3 : 12)
                }.foregroundStyle(.white)
            }
        }.ignoresSafeArea()
    }
}
