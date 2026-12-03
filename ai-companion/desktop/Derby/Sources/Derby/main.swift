import AppKit
import ServiceManagement

/// Derby for Mac: a draggable button with the dropdown of chats, a menu bar item, and the local hub.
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
        // One Derby at a time: if another copy is running (for this hub port), show it and quit this one.
        guard SingleCopy.claim() else {
            SingleCopy.askOtherToShow()
            NSApp.terminate(nil)
            return
        }
        SingleCopy.listen { [weak self] in self?.launcher?.showPinned() }
        Fonts.register()
        hub.start()
        launcher = LauncherController(hub: hub, bell: bell)
        appReader.onAway = { [weak self] keys in self?.hub.away = keys }
        // DERBY_FOLLOW=1 starts the reader for a test run (no saved setting needed)
        let follow = UserDefaults.standard.bool(forKey: Self.followKey) || ProcessInfo.processInfo.environment["DERBY_FOLLOW"] == "1"
        if follow && ClaudeAppReader.allowed { appReader.start() }
        buildMenu()
        launcher?.contextMenu = { [weak self] in self?.buttonMenu() ?? NSMenu() }
        // ⌘Q quits Derby only while one of Derby's own windows has the keyboard. Derby never comes to the front,
        // so without this ⌘Q goes to the app in front (it could quit Terminal).
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
            let mods = e.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if mods == .command, e.charactersIgnoringModifiers?.lowercased() == "q", NSApp.keyWindow != nil {
                NSApp.terminate(nil); return nil
            }
            return e
        }
    }

    /// Right-click on the button.
    private func buttonMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Open Derby", action: #selector(showLawn), keyEquivalent: ""))
        let settings = NSMenuItem(title: "Settings", action: nil, keyEquivalent: "")
        let sub = NSMenu()
        settingsItems().forEach(sub.addItem)
        settings.submenu = sub
        menu.addItem(settings)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Derby", action: #selector(quit), keyEquivalent: ""))
        menu.items.forEach { if $0.action != nil { $0.target = self } }
        return menu
    }

    /// Fresh copies of the settings (a menu item can only sit in one menu), with their current state.
    private func settingsItems() -> [NSMenuItem] {
        let connect = NSMenuItem(title: "Connect Claude Code…", action: #selector(connectClaudeCode), keyEquivalent: "")
        let follow = NSMenuItem(title: followItem.title, action: #selector(toggleFollow), keyEquivalent: "")
        let handoff = NSMenuItem(title: handoffItem.title, action: #selector(toggleHandoffIntoClaudeCode), keyEquivalent: "")
        let login = NSMenuItem(title: loginItem.title, action: #selector(toggleLogin), keyEquivalent: "")
        menuWillOpen(NSMenu())   // refresh the shared items' states, then copy them
        follow.state = followItem.state; handoff.state = handoffItem.state; login.state = loginItem.state
        let items = [connect, follow, handoff, .separator(), login]
        items.forEach { $0.target = self }
        return items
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
