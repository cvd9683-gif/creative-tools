import AppKit
import ServiceManagement

/// Derby for Mac: a draggable horse button that opens the full Derby window, a menu bar item, and the local hub.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let hub = Hub()
    let bell = Bell()
    let appReader = ClaudeAppReader()
    let followItem = NSMenuItem(title: "Follow the Claude app", action: #selector(toggleFollow), keyEquivalent: "")
    let handoffItem = NSMenuItem(title: "Start Claude Code with the project's last handoff", action: #selector(toggleHandoffIntoClaudeCode), keyEquivalent: "")
    static let followKey = "followClaudeApp"
    var launcher: LauncherController?
    var statusItem: NSStatusItem?
    let loginItem = NSMenuItem(title: "Start at login", action: #selector(toggleLogin), keyEquivalent: "")

    func applicationDidFinishLaunching(_ note: Notification) {
        Fonts.register()
        hub.start()
        launcher = LauncherController(hub: hub, bell: bell)
        appReader.onAway = { [weak self] keys in self?.hub.away = keys }
        // DERBY_FOLLOW=1 starts the reader for a test run (no saved setting needed)
        let follow = UserDefaults.standard.bool(forKey: Self.followKey) || ProcessInfo.processInfo.environment["DERBY_FOLLOW"] == "1"
        if follow && ClaudeAppReader.allowed { appReader.start() }
        buildMenu()
    }

    func applicationWillTerminate(_ note: Notification) { hub.stop() }

    private func buildMenu() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "flag.checkered", accessibilityDescription: "Derby")
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Show Derby", action: #selector(showLawn), keyEquivalent: "l"))
        menu.addItem(NSMenuItem(title: "Connect Claude Code…", action: #selector(connectClaudeCode), keyEquivalent: ""))
        menu.addItem(followItem)
        menu.addItem(handoffItem)
        menu.addItem(.separator())
        menu.addItem(loginItem)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Derby", action: #selector(quit), keyEquivalent: "q"))
        menu.items.forEach { $0.target = self }
        menu.delegate = self
        item.menu = menu
        statusItem = item
    }

    @objc func showLawn() { launcher?.showPinned() }

    @objc func connectClaudeCode() {
        let out = hub.connectClaudeCode()
        let alert = NSAlert()
        alert.messageText = "Connect Claude Code"
        alert.informativeText = out.trimmingCharacters(in: .whitespacesAndNewlines) + "\n\nStart a new Claude Code session for it to show up."
        NSApp.activate()
        alert.runModal()
    }

    /// Follow the Claude app through Accessibility. Turning it on asks macOS for Accessibility permission the first
    /// time (System Settings › Privacy & Security › Accessibility); Derby starts reading once it's allowed.
    @objc func toggleFollow() {
        let on = !UserDefaults.standard.bool(forKey: Self.followKey)
        UserDefaults.standard.set(on, forKey: Self.followKey)
        if !on { appReader.stop(); hub.away = []; return }
        if ClaudeAppReader.allowed { appReader.start(); return }
        ClaudeAppReader.askForPermission()
        // start as soon as the permission is granted
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] t in
            MainActor.assumeIsolated {
                guard let self, UserDefaults.standard.bool(forKey: Self.followKey) else { t.invalidate(); return }
                if ClaudeAppReader.allowed { self.appReader.start(); t.invalidate() }
            }
        }
    }

    @objc func toggleHandoffIntoClaudeCode() { hub.setHandoffIntoClaudeCode(!hub.handoffIntoClaudeCode) }

    @objc func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            let alert = NSAlert(error: error)
            NSApp.activate()
            alert.runModal()
        }
    }

    @objc func quit() { NSApp.terminate(nil) }
}

extension AppDelegate: NSMenuDelegate {
    func menuWillOpen(_ menu: NSMenu) {
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        handoffItem.state = hub.handoffIntoClaudeCode ? .on : .off
        followItem.state = UserDefaults.standard.bool(forKey: Self.followKey) ? (ClaudeAppReader.allowed ? .on : .mixed) : .off
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
