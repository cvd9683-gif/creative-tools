import AppKit
import ServiceManagement

/// Derby for Mac: a draggable button with the dropdown of chats, a menu bar item, and the local hub.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let hub = Hub()
    let bell = Bell()
    /// Desktop chat apps Derby can follow through Accessibility, each switched on by you.
    private var relaunchTimer: Timer?
    let readers: [String: AppReader] = ["claude": AppReader(AppReader.claude), "grok": AppReader(AppReader.grok)]
    static func followKey(_ app: String) -> String { app == "claude" ? "followClaudeApp" : "follow\(app.capitalized)App" }
    func following(_ app: String) -> Bool { UserDefaults.standard.bool(forKey: Self.followKey(app)) }
    let followItem = NSMenuItem(title: "Follow the Claude app", action: #selector(toggleFollow), keyEquivalent: "")
    let followGrokItem = NSMenuItem(title: "Follow the Grok app", action: #selector(toggleFollowGrok), keyEquivalent: "")
    let handoffItem = NSMenuItem(title: "Start Claude Code with the project's last handoff", action: #selector(toggleHandoffIntoClaudeCode), keyEquivalent: "")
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
        dlog("Derby started, Accessibility trusted: \(AppReader.allowed ? "yes" : "no")")
        hub.start()
        launcher = LauncherController(hub: hub, bell: bell)
        for r in readers.values { r.onAway = { [weak self] _ in self?.updateAway() } }
        // DERBY_FOLLOW=claude,grok (or 1 for the Claude app) starts readers for a test run, no saved setting needed
        let env = ProcessInfo.processInfo.environment["DERBY_FOLLOW"] ?? ""
        let forced = Set((env == "1" ? "claude" : env).split(separator: ",").map(String.init))
        for (app, r) in readers where (following(app) || forced.contains(app)) && AppReader.allowed { r.start() }
        // Claude app opened without the desktop flags while Follow is on: ask (in the dropdown) to reopen it once
        relaunchTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let l = self.launcher, let r = self.readers["claude"] else { return }
                // Accessibility allowed while Derby runs (or re-added after a rebuild): start the followed readers
                // now, not only at launch or when you flip Follow
                if AppReader.allowed {
                    for (app, reader) in self.readers where self.following(app) || forced.contains(app) { reader.start() }
                }
                l.model.relaunch.check(following: (self.following("claude") || forced.contains("claude")) && AppReader.allowed,
                                       replyRunning: r.replyRunning)
            }
        }
        buildMenu()
        launcher?.contextMenu = { [weak self] in self?.buttonMenu() ?? NSMenu() }
        launcher?.afterFirstRun = { [weak self] in if SetupModel.shouldShow { self?.showSetup() } }
        // DERBY_FORCE=setup shows the setup screen; setup-auto also turns on Claude Code
        // (run it with HOME pointed at a scratch folder: the installer writes there)
        if let f = ProcessInfo.processInfo.environment["DERBY_FORCE"], f.hasPrefix("setup") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                self?.showSetup()
                guard f == "setup-auto", let m = self?.setupModel else { return }
                m.setClaudeCode(true)
            }
        }
        NSApp.mainMenu = Self.editMenu()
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
    @objc private func endSession() { launcher?.endSession() }
    @objc private func showBrowserSteps() { launcher?.showFirstRun() }

    private func buttonMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Open Derby", action: #selector(showLawn), keyEquivalent: ""))
        // ends every chat, so it lives here and never next to Print
        menu.addItem(NSMenuItem(title: "End session", action: #selector(endSession), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "See browser chats too…", action: #selector(showBrowserSteps), keyEquivalent: ""))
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
        let setup = NSMenuItem(title: "Set up Derby…", action: #selector(showSetup), keyEquivalent: "")
        let connect = NSMenuItem(title: "Connect Claude Code…", action: #selector(connectClaudeCode), keyEquivalent: "")
        let follow = NSMenuItem(title: followItem.title, action: #selector(toggleFollow), keyEquivalent: "")
        let followGrok = NSMenuItem(title: followGrokItem.title, action: #selector(toggleFollowGrok), keyEquivalent: "")
        let handoff = NSMenuItem(title: handoffItem.title, action: #selector(toggleHandoffIntoClaudeCode), keyEquivalent: "")
        let login = NSMenuItem(title: loginItem.title, action: #selector(toggleLogin), keyEquivalent: "")
        menuWillOpen(NSMenu())   // refresh the shared items' states, then copy them
        follow.state = followItem.state; followGrok.state = followGrokItem.state; handoff.state = handoffItem.state; login.state = loginItem.state
        let items = [setup, .separator(), connect, follow, followGrok, handoff, .separator(), login]
        items.forEach { $0.target = self }
        return items
    }

    func applicationWillTerminate(_ note: Notification) {
        // A receipt open at quit (logout, restart, build.sh) goes back on the ready list, not left open unseen.
        if hub.receiptOpen { hub.actNow("receiptLater", []) }
        hub.stop()
    }

    private func buildMenu() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "flag.checkered", accessibilityDescription: "Derby")
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Show Derby", action: #selector(showLawn), keyEquivalent: "l"))
        menu.addItem(NSMenuItem(title: "Set up Derby…", action: #selector(showSetup), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Connect Claude Code…", action: #selector(connectClaudeCode), keyEquivalent: ""))
        menu.addItem(followItem)
        menu.addItem(followGrokItem)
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

    @objc func showSetup() {
        let root = hub.root
        let m = SetupModel(
            following: { [weak self] in self?.following($0) ?? false },
            setFollow: { [weak self] app, on in self?.setFollow(app, on) },
            hooks: { on in Hub.runInstaller(root: root, on ? "--write" : "--remove") })
        setupModel = m
        launcher?.showSetup(m)
    }
    private(set) var setupModel: SetupModel?

    /// No menu bar of its own (Derby is a menu bar app), but text fields need Edit's shortcuts for ⌘V, ⌘C, ⌘A.
    static func editMenu() -> NSMenu {
        let main = NSMenu(), editItem = NSMenuItem(), edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        main.addItem(editItem)
        return main
    }

    @objc func connectClaudeCode() {
        let out = hub.connectClaudeCode()
        let alert = NSAlert()
        alert.messageText = "Connect Claude Code"
        alert.informativeText = out.trimmingCharacters(in: .whitespacesAndNewlines) + "\n\nStart a new Claude Code session for it to show up."
        NSApp.activate()
        alert.runModal()
    }

    @objc func toggleFollow() { setFollow("claude", !following("claude")) }
    @objc func toggleFollowGrok() { setFollow("grok", !following("grok")) }

    private func updateAway() { hub.away = readers.values.reduce(into: Set<String>()) { $0.formUnion($1.away) } }

    /// Follow a desktop app through Accessibility. Turning it on asks macOS for Accessibility permission the first
    /// time (System Settings › Privacy & Security › Accessibility), and only then; Derby starts reading once allowed.
    func setFollow(_ app: String, _ on: Bool) {
        guard let r = readers[app] else { return }
        UserDefaults.standard.set(on, forKey: Self.followKey(app))
        if !on { r.stop(); r.forget(); updateAway(); return }
        if AppReader.allowed { r.start(); return }
        AppReader.askForPermission()
        // start as soon as the permission is granted
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] t in
            MainActor.assumeIsolated {
                guard let self, self.following(app) else { t.invalidate(); return }
                if AppReader.allowed { r.start(); t.invalidate() }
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
        followItem.state = following("claude") ? (AppReader.allowed ? .on : .mixed) : .off
        followGrokItem.state = following("grok") ? (AppReader.allowed ? .on : .mixed) : .off
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
