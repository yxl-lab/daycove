import AppKit
import SwiftUI
import XiYuCore

/// Render the same SwiftUI trees as the app into private, offscreen windows.
/// No desktop capture, accessibility permission, or production journal required.
@main
@MainActor
struct PreviewChecks {
    static let destination = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)

    static func draw<V: View>(_ name: String, _ view: V, width: Int, height: Int,
                              dark: Bool = false) async throws {
        let rect = CGRect(x: 0, y: 0, width: width, height: height)
        let window = NSWindow(contentRect: rect, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.backgroundColor = .clear
        window.isOpaque = false
        let content = view.environment(\.colorScheme, dark ? .dark : .light)
            .frame(width: CGFloat(width),height: CGFloat(height))
        let host = NSHostingView(rootView: content)
        host.frame = rect
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(nanoseconds: 150_000_000)
        host.layoutSubtreeIfNeeded()
        let bitmap = host.bitmapImageRepForCachingDisplay(in: rect)!
        host.cacheDisplay(in: rect, to: bitmap)
        let bytes = bitmap.representation(using: .png, properties: [:])!
        guard bytes.count > 2500 else { throw CocoaError(.fileReadCorruptFile) }
        try bytes.write(to: destination.appendingPathComponent(name + ".png"), options: .atomic)
        print("\(name)  \(bitmap.pixelsWide) × \(bitmap.pixelsHigh)")
        window.close()
    }

    static func main() async throws {
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)
        let session = Session(quick: false, inMemory: true)
        precondition(!session.enabled && !session.preferences.companion)
        session.preferences.language = .english
        session.preferences.ounces = true
        session.preferences.glassML = 237
        let view = PreferencesView(session: session, hasNotch: false) {}
        try await draw("reminders-en",view,width:676,height:582)
        session.configure(.eyes) { $0.enabled = true }
        session.togglePause()
        session.preferences.language = .simplified
        session.preferences.ounces = false
        session.preferences.glassML = 250
        session.preferences.companion = true
        session.log(.water)
        session.log(.stretch)
        session.togglePause()
        try await draw("reminders-zh",view,width:676,height:582)
        try await draw("overview-zh",Overview(session:session) {},width:366,height:336,dark:true)
        session.page = .preferences
        session.preferences.language = .english
        try await draw("settings-en",view,width:676,height:582,dark:true)
        session.start(.eyes)
        try await draw("eyes-en",BreakView(session:session,kind:.eyes),width:1080,height:700)
        session.snooze()
        precondition(session.engine.remainingSeconds(for:.eyes)! > 299)
        session.start(.stretch)
        try await draw("stretch-en",BreakView(session:session,kind:.stretch),width:1080,height:700)
        session.skip()
        session.start(.water)
        try await draw("water-en",WaterView(session:session),width:440,height:64)
        session.confirm()
        precondition(session.today.waterMilliliters == 500)
        precondition(session.today.count(kind:.eyes,outcome:.snoozed) == 1)
        precondition(session.today.count(kind:.stretch,outcome:.skipped) == 1)
        session.page = .journal
        try await draw("activity-en",view,width:676,height:582)
        session.preferences.language = .simplified
        try await draw("activity-zh",view,width:676,height:582,dark:true)
        session.configure(.eyes) { $0.enabled = false }
        session.clearHistory()
        precondition(session.today.entryCount == 0 && !session.enabled && session.engine.activeReminder == nil)
        print("Offscreen flow passed")
    }
}
