import AppKit
import ApplicationServices
import Foundation

/// Follows the Claude desktop app through Accessibility (SCOPE Must 5). Only reads: it never clicks or types there.
///
/// What Step 0 found (TESTING §2c, desktop/ax-probe.swift, ax-watch.swift):
/// - The app's page is readable while its window is on the current desktop. A reply is being written while a button
///   labelled "Stop response" shows; it goes away when the reply is done.
/// - On another desktop (or minimized) the app stops updating what it exposes, so anything read there is stale.
///   Then the lane says "Can't see this chat right now" and nothing is sent, rather than show an old state as current.
///
/// Sent to the hub (`POST /api/chat`, surface "app"): the chat's name, working or done, and how many replies started
/// this session (each one means you sent a message, which is what puts a chat on the lawn). Never the chat's text.
@MainActor
final class ClaudeAppReader {
    static let bundleId = "com.anthropic.claudefordesktop"

    /// Keys of app chats Derby can't see right now (window on another desktop, minimized, or another chat showing
    /// while this one was mid-reply). The lanes show "Can't see this chat right now" for them.
    private(set) var away: Set<String> = []
    var onAway: ((Set<String>) -> Void)?

    private var timer: Timer?
    private var axPid: pid_t = 0
    private var quietTicks = 0
    private var last: [String: Sent] = [:]          // per chat key: what we last told the hub
    private struct Sent: Equatable { var title: String; var working: Bool; var count: Int }

    /// Accessibility is a Mac privacy setting: Derby asks for it only when Cathy turns this on from the menu.
    static var allowed: Bool { AXIsProcessTrusted() }
    static func askForPermission() {
        _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
    }

    func start() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }
    func stop() { timer?.invalidate(); timer = nil }

    private func tick() {
        guard Self.allowed,
              let app = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == Self.bundleId }) else {
            setAway([]); return
        }
        let root = AXUIElementCreateApplication(app.processIdentifier)
        if axPid != app.processIdentifier {
            // Electron builds its accessibility tree only when asked
            AXUIElementSetAttributeValue(root, "AXManualAccessibility" as CFString, kCFBooleanTrue)
            axPid = app.processIdentifier
        }
        // The window list only covers the current desktop, so "no usable window" = can't see it right now.
        let wins = ((Self.attr(root, kAXWindowsAttribute) as? [AXUIElement]) ?? [])
            .filter { Self.str($0, kAXSubroleAttribute) == "AXStandardWindow" && (Self.attr($0, kAXMinimizedAttribute) as? Bool) != true }
        guard let win = wins.max(by: { Self.area($0) < Self.area($1) }) else {
            // keep the chats we know about, but say we can't see them; send nothing stale
            setAway(Set(last.keys)); return
        }
        var scan = Scan()
        Self.walk(win, 0, &scan)
        guard scan.web != nil else { setAway(Set(last.keys)); return }   // page not built yet
        guard scan.isChat, let path = scan.chatPath else { setAway(Set(last.compactMap { $0.value.working ? $0.key : nil })); return }

        // "Stop response" can blink while a reply renders: call it done only after it's gone for 2 s
        if scan.working { quietTicks = 0 } else { quietTicks += 1 }
        let key = "claude-app:" + path
        let wasWorking = last[key]?.working ?? false
        if wasWorking && !scan.working && quietTicks < 2 { scan.working = true }
        let title = scan.title ?? "Claude app"
        // first sight: what's on the page already is the baseline, so only new messages put the chat on the lawn
        var sent = last[key] ?? Sent(title: title, working: false, count: scan.yours)
        if scan.working && !sent.working { sent.count += 1 }    // a reply started: you sent a message
        sent.count = max(sent.count, scan.yours)                 // or a new bubble of yours appeared
        sent.working = scan.working
        sent.title = title

        // Another chat that was mid-reply when you switched away is out of sight now: don't show it as running.
        var nowAway = Set(last.compactMap { k, v in k != key && v.working ? k : nil })
        nowAway.remove(key)
        setAway(nowAway)

        if last[key] != sent {
            post(key: key, sent: sent, first: last[key] == nil)
            last[key] = sent
        }
    }

    private func setAway(_ keys: Set<String>) {
        guard keys != away else { return }
        away = keys
        NSLog("[derby] Claude app: can't see %d chat(s) right now", keys.count)
        onAway?(keys)
    }

    private func post(key: String, sent: Sent, first: Bool) {
        var update: [String: Any] = ["service": "claude", "title": sent.title, "userMessageCount": sent.count]
        // A chat seen for the first time starts quietly (idle); after that, working / done like the browser reader.
        update["state"] = sent.working ? "working" : (first ? "idle" : "done")
        var req = URLRequest(url: Hub.base.appendingPathComponent("api/chat"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["key": key, "surface": "app", "update": update])
        URLSession.shared.dataTask(with: req).resume()
    }

    // MARK: reading the tree

    private struct Scan { var nodes = 0; var web: AXUIElement?; var chatPath: String?; var title: String?; var working = false; var yours = 0; var isChat = false }
    /// Your messages are drawn in bubbles with this class (Dec 3, Claude app). Counted, never read.
    static let userBubble = "bg-[var(--cds-bg-user-message)]"

    private static func walk(_ el: AXUIElement, _ depth: Int, _ s: inout Scan) {
        if s.nodes > 8000 || depth > 90 { return }
        s.nodes += 1
        let role = str(el, kAXRoleAttribute)
        if role == "AXWebArea" && s.web == nil {
            s.web = el
            // chats are /chat/<id>. Claude Code sessions in the app (/epitaxy/session_<id>) are left to the
            // Claude Code hooks: there the bubble count jumped 4 → 14 in 15 s and no "Stop response" showed (Dec 3).
            if let u = attr(el, "AXURL") as? URL { s.chatPath = u.path; s.isChat = u.path.hasPrefix("/chat/") }
            // the page title is the chat's name, e.g. "Plan the trip - Claude"
            if let t = str(el, kAXTitleAttribute) {
                let name = t.replacingOccurrences(of: #"\s+[-–—]\s+Claude$"#, with: "", options: .regularExpression)
                if !name.isEmpty && name != "Claude" { s.title = String(name.prefix(120)) }
            }
        }
        if let cl = attr(el, "AXDOMClassList") as? [String], cl.contains(userBubble) { s.yours += 1 }
        if role == "AXButton", !s.working {
            for k in [kAXTitleAttribute, kAXDescriptionAttribute] where str(el, k) == "Stop response" { s.working = true }
        }
        if let kids = attr(el, kAXChildrenAttribute) as? [AXUIElement] { for k in kids { walk(k, depth + 1, &s) } }
    }

    private static func attr(_ el: AXUIElement, _ name: String) -> AnyObject? {
        var v: AnyObject?
        return AXUIElementCopyAttributeValue(el, name as CFString, &v) == .success ? v : nil
    }
    private static func str(_ el: AXUIElement, _ name: String) -> String? { (attr(el, name) as? String).flatMap { $0.isEmpty ? nil : $0 } }
    private static func area(_ w: AXUIElement) -> Double {
        guard let v = attr(w, kAXSizeAttribute) else { return 0 }
        var s = CGSize.zero
        AXValueGetValue(v as! AXValue, .cgSize, &s)
        return s.width * s.height
    }
}
