import AppKit
import ServiceManagement

/// Derby for Mac: a draggable horse button that opens the full Derby window, a menu bar item, and the local hub.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let hub = Hub()
    let bell = Bell()
    var launcher: LauncherController?
    var statusItem: NSStatusItem?
    let loginItem = NSMenuItem(title: "Start at login", action: #selector(toggleLogin), keyEquivalent: "")

    func applicationDidFinishLaunching(_ note: Notification) {
        Fonts.register()
        hub.start()
        launcher = LauncherController(hub: hub, bell: bell)
        buildMenu()
    }

    func applicationWillTerminate(_ note: Notification) { hub.stop() }

    private func buildMenu() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "flag.checkered", accessibilityDescription: "Derby")
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Show full lawn", action: #selector(showLawn), keyEquivalent: "l"))
        menu.addItem(NSMenuItem(title: "Connect Claude Code…", action: #selector(connectClaudeCode), keyEquivalent: ""))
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
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
