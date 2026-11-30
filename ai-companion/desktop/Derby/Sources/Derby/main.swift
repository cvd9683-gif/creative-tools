import AppKit
import ServiceManagement
import WebKit

/// Derby for Mac: the island at the top of the screen, a menu bar item, and the local hub it starts.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let hub = Hub()
    let bell = Bell()
    var island: IslandController?
    var statusItem: NSStatusItem?
    var lawnWindow: NSWindow?
    let loginItem = NSMenuItem(title: "Start at login", action: #selector(toggleLogin), keyEquivalent: "")

    func applicationDidFinishLaunching(_ note: Notification) {
        Fonts.register()
        hub.start()
        island = IslandController(hub: hub, bell: bell)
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

    @objc func showLawn() {
        if lawnWindow == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 980, height: 680), styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
            w.title = "Derby"
            w.isReleasedWhenClosed = false
            w.contentView = WKWebView(frame: w.contentLayoutRect)
            w.center()
            lawnWindow = w
        }
        (lawnWindow?.contentView as? WKWebView)?.load(URLRequest(url: Hub.base))
        NSApp.activate()
        lawnWindow?.makeKeyAndOrderFront(nil)
    }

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
