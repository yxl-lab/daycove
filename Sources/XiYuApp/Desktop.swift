import AppKit
import SwiftUI
import XiYuCore

private extension NSScreen {
    var notch: CGPoint? {
        let number = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        let builtIn = number.map { CGDisplayIsBuiltin($0.uint32Value) != 0 } ?? false
        return ScreenLayout.anchor(frame: frame, builtIn: builtIn, safeTop: safeAreaInsets.top,
                                   left: auxiliaryTopLeftArea, right: auxiliaryTopRightArea)
    }
}

private final class ClickHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
private final class FloatingPanel: NSPanel {
    var supportsKeys = false
    override var canBecomeKey: Bool { supportsKeys }
    override var canBecomeMain: Bool { false }

    init<Content: View>(_ title: String, content: Content, fullFrame: NSRect? = nil) {
        let host = ClickHostingView(rootView: content)
        let rect = fullFrame ?? NSRect(origin: .zero, size: host.fittingSize)
        super.init(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        self.title = title
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = fullFrame == nil
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        level = .statusBar
        host.sizingOptions = []
        host.frame = NSRect(origin: .zero, size: rect.size)
        contentView = host
        setFrame(rect, display: false)
    }

    func show(below point: CGPoint, on screen: NSScreen) {
        setFrame(ScreenLayout.panel(size: frame.size, below: point, in: screen.frame), display: true)
        orderFrontRegardless()
    }
}

@MainActor
final class Desktop: NSObject {
    let session: Session
    private var item: NSStatusItem?
    private var handle: FloatingPanel?
    private var overview: FloatingPanel?
    private var preferences: NSWindow?
    private var alerts: [FloatingPanel] = []
    private var presented: ReminderKind?
    private var outsideMonitors: [Any] = []

    private var notchScreen: NSScreen? { NSScreen.screens.first { $0.notch != nil } }

    init(session: Session) {
        self.session = session
        super.init()
        session.presentationChanged = { [weak self] in self?.sync() }
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(switchedApp(_:)),
            name: NSWorkspace.didActivateApplicationNotification, object: nil)
        installEntry()
    }

    private func installEntry() {
        if let screen = notchScreen, let point = screen.notch {
            if let item { NSStatusBar.system.removeStatusItem(item); self.item = nil }
            let handle = FloatingPanel(session.t.app, content: NotchHandle(session: session) { [weak self] in
                self?.toggleOverview()
            })
            self.handle = handle
            handle.show(below: point, on: screen)
        } else if item == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            let button = item.button
            button?.image = NSImage(systemSymbolName: "water.waves", accessibilityDescription: session.t("展开息屿","Open Daycove"))
            button?.image?.isTemplate = true
            if button?.image == nil { button?.title = "D" }
            button?.target = self
            button?.action = #selector(toggleOverview)
            button?.toolTip = session.t("息屿 · 查看提醒","Daycove · Show reminders")
            self.item = item
        }
    }

    @objc private func screensChanged() {
        closeOverview()
        handle?.orderOut(nil)
        handle = nil
        removeAlerts()
        installEntry()
        if let preferences { preferences.contentView = preferencesContent() }
        sync()
    }

    @objc private func switchedApp(_ note: Notification) {
        guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
        closeOverview()
        // A deliberate switch should immediately reveal the chosen app.
        if let presented, presented != .water, app.activationPolicy == .regular {
            session.dismissForSwitch()
        }
    }

    private func preferencesContent() -> NSView {
        let host = NSHostingView(rootView: PreferencesView(session: session, hasNotch: notchScreen != nil) { [weak self] in
            guard let self else { return }
            if let button = self.item?.button { button.performClick(nil) }
            else { self.toggleOverview() }
        })
        if #available(macOS 13.3, *) { host.safeAreaRegions = [] }
        return host
    }

    func openPreferences() {
        closeOverview()
        if let presented, presented != .water { session.dismissForSwitch() }
        if preferences == nil {
            let host = preferencesContent()
            let window = NSWindow(contentRect: NSRect(origin: .zero,size: host.fittingSize),
                                  styleMask: [.titled,.closable,.fullSizeContentView],
                                  backing: .buffered, defer: false)
            window.title = session.t.app
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.isMovableByWindowBackground = true
            window.isReleasedWhenClosed = false
            window.backgroundColor = .windowBackgroundColor
            window.contentView = host
            window.center()
            preferences = window
        }
        NSApp.activate(ignoringOtherApps: true)
        preferences?.makeKeyAndOrderFront(nil)
    }

    @objc private func toggleOverview() {
        if overview != nil { closeOverview(); return }
        guard !session.away else { return }
        let panel = FloatingPanel(session.t("息屿 · 概览","Daycove · Overview"), content: Overview(session: session) { [weak self] in
            self?.openPreferences()
        })
        if let screen = notchScreen, let handle {
            panel.show(below: NSPoint(x: handle.frame.midX, y: handle.frame.minY - 4), on: screen)
        } else if let button = item?.button, let window = button.window, let screen = window.screen {
            let rect = window.convertToScreen(button.convert(button.bounds,to: nil))
            panel.show(below: NSPoint(x: rect.midX, y: rect.minY - 5), on: screen)
        } else { openPreferences(); return }
        overview = panel
        panel.supportsKeys = true
        panel.makeKey()
        let masks: NSEvent.EventTypeMask = [.leftMouseDown,.rightMouseDown,.otherMouseDown]
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: masks, handler: { [weak self] _ in
            self?.closeOverview()
        }) { outsideMonitors.append(monitor) }
        if let monitor = NSEvent.addLocalMonitorForEvents(matching: masks, handler: { [weak self] event in
            if let self, event.window !== self.overview, event.window !== self.handle,
               event.window !== self.item?.button?.window { self.closeOverview() }
            return event
        }) { outsideMonitors.append(monitor) }
    }

    private func closeOverview() {
        outsideMonitors.forEach(NSEvent.removeMonitor)
        outsideMonitors.removeAll()
        overview?.orderOut(nil)
        overview = nil
    }

    private func removeAlerts() {
        alerts.forEach { $0.orderOut(nil) }
        alerts.removeAll()
        presented = nil
    }

    private var displayedLanguage: AppLanguage?
    private func sync() {
        if displayedLanguage != session.t {
            displayedLanguage = session.t
            preferences?.title = session.t.app
            item?.button?.toolTip = session.t("息屿 · 查看提醒","Daycove · Show reminders")
            item?.button?.setAccessibilityLabel(session.t("展开息屿","Open Daycove"))
        }
        if session.away {
            closeOverview()
            removeAlerts()
            handle?.orderOut(nil)
            return
        }
        let active = session.engine.activeReminder?.kind
        if active == nil { handle?.orderFrontRegardless() }
        if active == presented { return }
        removeAlerts()
        guard let active else { return }
        closeOverview()
        handle?.orderOut(nil)
        presented = active
        if active == .water {
            guard let screen = notchScreen ?? NSScreen.main ?? NSScreen.screens.first else { return }
            let panel = FloatingPanel(session.t("息屿 · 喝水","Daycove · Water"), content: WaterView(session: session))
            let top = screen.notch?.y ?? min(screen.visibleFrame.maxY, screen.frame.maxY - 24)
            panel.show(below: NSPoint(x: screen.notch?.x ?? screen.frame.midX, y: top - 6), on: screen)
            alerts.append(panel)
        } else {
            let keyScreen = session.startedByUser ? NSScreen.main : (NSApp.isActive && preferences?.isKeyWindow == true ? preferences?.screen : nil)
            for screen in NSScreen.screens {
                let panel = FloatingPanel(session.t.app + " · " + session.t.name(active), content: BreakView(session: session,kind: active),
                                          fullFrame: screen.frame)
                panel.supportsKeys = true
                panel.orderFrontRegardless()
                if screen == keyScreen { panel.makeKey() }
                alerts.append(panel)
            }
        }
    }
}
