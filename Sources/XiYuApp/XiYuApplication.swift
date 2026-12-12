import AppKit

@main
@MainActor
final class XiYuApplication: NSObject, NSApplicationDelegate {
    private var desktop: Desktop?
    private var monitor: PresenceMonitor?

    static func main() {
        let app = NSApplication.shared
        let delegate = XiYuApplication()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let quick = CommandLine.arguments.contains("--quick")
        let session = Session(quick: quick)
        installMenus(session.t)
        session.optionsChanged = { [weak self] in self?.installMenus($0) }
        let desktop = Desktop(session: session)
        self.desktop = desktop
        let monitor = PresenceMonitor { [weak session] away in session?.setAway(away) }
        self.monitor = monitor
        session.monitorNeeded = { [weak monitor] needed in
            if needed { monitor?.start() } else { monitor?.stop() }
        }
        session.startClock()
        desktop.openPreferences()
    }

    private func installMenus(_ t: AppLanguage) {
        let main = NSMenu()
        let appMenu = NSMenu(title:t.app)
        main.addItem(withTitle:t.app,action:nil,keyEquivalent:"").submenu = appMenu
        appMenu.addItem(withTitle:t("关闭窗口","Close Window"), action:#selector(NSWindow.performClose(_:)), keyEquivalent:"w")
        appMenu.addItem(withTitle:t("退出息屿","Quit Daycove"), action:#selector(NSApplication.terminate(_:)), keyEquivalent:"q")
        let edit = NSMenu(title:t("编辑","Edit"))
        main.addItem(withTitle:edit.title,action:nil,keyEquivalent:"").submenu = edit
        edit.addItem(withTitle:t("剪切","Cut"), action:#selector(NSText.cut(_:)), keyEquivalent:"x")
        edit.addItem(withTitle:t("拷贝","Copy"), action:#selector(NSText.copy(_:)), keyEquivalent:"c")
        edit.addItem(withTitle:t("粘贴","Paste"), action:#selector(NSText.paste(_:)), keyEquivalent:"v")
        edit.addItem(withTitle:t("全选","Select All"), action:#selector(NSText.selectAll(_:)), keyEquivalent:"a")
        NSApp.mainMenu = main
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        desktop?.openPreferences()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) { monitor?.stop() }
}
