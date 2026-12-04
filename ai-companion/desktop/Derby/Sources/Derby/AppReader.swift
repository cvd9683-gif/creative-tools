import AppKit
import ApplicationServices
import Foundation

/// Follows a desktop chat app (the Claude app, the Grok app) through Accessibility (SCOPE Must 5). Only reads:
/// it never clicks or types there. What differs per app is in `Profile`.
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
final class AppReader {
    struct Profile {
        let name: String              // for the log
        let appName: String           // the app as it's called on the Mac, for the log
        let bundleId: String
        let service: String           // hub service: claude | grok
        let keyPrefix: String         // hub key: "<prefix><page path>"
        let stopLabels: Set<String>   // a button with one of these titles shows while a reply is being written
        let isChat: (String) -> Bool  // which page paths are chats Derby follows
        let userBubble: String?       // AXDOMClassList class on your messages (counted, never read)
        let titleSuffix: String       // removed from the page title, e.g. " - Claude"
        /// Read the app's sidebar instead of the open chat: one button per bot, its label carrying the state
        /// ("<bot>", "<bot>, Working", "<bot>, Unread activity"). Grok Bot works this way (TESTING §2r).
        var sidebar = false
    }

    static let claude = Profile(
        name: "Claude app", appName: "Claude", bundleId: "com.anthropic.claudefordesktop", service: "claude", keyPrefix: "claude-app:",
        stopLabels: ["Stop response"],
        // chats are /chat/<id>. Claude Code sessions in the app (/epitaxy/session_<id>) are left to the
        // Claude Code hooks: there the bubble count jumped 4 → 14 in 15 s and no "Stop response" showed (Dec 3).
        isChat: { $0.hasPrefix("/chat/") },
        userBubble: "bg-[var(--cds-bg-user-message)]",
        titleSuffix: #"\s+[-–—]\s+Claude$"#)

    /// Grok Bot, Cathy's Grok app (`osascript -e 'id of app "Grok Bot"'`, Dec 4). A multi-bot app with no chat URL
    /// and no Stop button: each bot's sidebar button says whether it's working or has something new.
    static let grok = Profile(
        name: "Grok app", appName: "Grok Bot", bundleId: "com.anysphere.sand", service: "grok", keyPrefix: "grok-app:",
        stopLabels: [], isChat: { _ in false }, userBubble: nil, titleSuffix: "",
        sidebar: true)

    let profile: Profile
    init(_ profile: Profile) { self.profile = profile }

    /// Keys of app chats Derby can't see right now (window on another desktop, minimized, or another chat showing
    /// while this one was mid-reply). The lanes show "Can't see this chat right now" for them.
    private(set) var away: Set<String> = []
    var onAway: ((Set<String>) -> Void)?

    private var timer: Timer?
    private var axPid: pid_t = 0
    private var quietTicks = 0
    private var last: [String: Sent] = [:]          // per chat key: what we last told the hub
    /// The window's Stop button, as last seen. Kept while the window is out of sight, so Derby never assumes a
    /// reply has ended just because it can't see it.
    private(set) var replyRunning = false
    private struct Sent: Equatable { var title: String; var working: Bool; var count: Int }

    /// Accessibility is a Mac privacy setting: Derby asks for it only when Cathy turns this on from the menu.
    static var allowed: Bool { AXIsProcessTrusted() }
    static func askForPermission() {
        _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
    }

    func start() {
        if timer == nil {
            let app = NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == profile.bundleId }
            dlog("\(profile.name == "Grok app" ? "Grok" : profile.name) reader on, trusted: \(Self.allowed ? "yes" : "no"), \(profile.appName) running: \(app.map { "yes (\($0.processIdentifier))" } ?? "no")")
        }
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }
    func stop() { timer?.invalidate(); timer = nil }
    /// Switched off: drop what we knew, so no lane keeps saying "can't see".
    func forget() { last = [:]; bots = [:]; setAway([]) }

    private func tick() {
        guard Self.allowed,
              let app = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == profile.bundleId }) else {
            setAway([]); return
        }
        let root = AXUIElementCreateApplication(app.processIdentifier)
        if axPid != app.processIdentifier {
            // Electron builds its accessibility tree only when asked
            let r = AXUIElementSetAttributeValue(root, "AXManualAccessibility" as CFString, kCFBooleanTrue)
            axPid = app.processIdentifier
            dlog("\(profile.appName) pid \(app.processIdentifier): asked it to build its accessibility tree (\(r == .success ? "ok" : "AX error \(r.rawValue)"))")
        }
        // The window list only covers the current desktop, so "no usable window" = can't see it right now.
        let wins = ((Self.attr(root, kAXWindowsAttribute) as? [AXUIElement]) ?? [])
            .filter { Self.str($0, kAXSubroleAttribute) == "AXStandardWindow" && (Self.attr($0, kAXMinimizedAttribute) as? Bool) != true }
        guard let win = wins.max(by: { Self.area($0) < Self.area($1) }) else {
            // keep the chats we know about, but say we can't see them; send nothing stale
            if lastSidebar != "no window" && profile.sidebar { dlog("Grok sidebar: no \(profile.appName) window on this desktop (or minimized)"); lastSidebar = "no window" }
            setAway(Set(last.keys).union(bots.keys.map { profile.keyPrefix + $0 })); return
        }
        if profile.sidebar { readSidebar(win); return }
        var scan = Scan()
        walk(win, 0, &scan)
        guard scan.web != nil else { setAway(Set(last.keys)); return }   // page not built yet
        replyRunning = scan.working
        guard scan.isChat, let path = scan.chatPath else { setAway(Set(last.compactMap { $0.value.working ? $0.key : nil })); return }

        // "Stop response" can blink while a reply renders: call it done only after it's gone for 2 s
        if scan.working { quietTicks = 0 } else { quietTicks += 1 }
        let key = profile.keyPrefix + path
        let wasWorking = last[key]?.working ?? false
        if wasWorking && !scan.working && quietTicks < 2 { scan.working = true }
        let title = scan.title ?? profile.name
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

    // MARK: sidebar apps (Grok Bot)

    private struct Bot: Equatable { var working = false; var unread = false; var count = 0 }
    private var bots: [String: Bot] = [:]
    private var lastSidebar = ""   // bots that have worked at least once this run
    static let working = "Working", unread = "Unread activity"

    /// "porty, Unread activity, Working" → ("porty", working, unread). Nil if the label carries no state words and
    /// isn't a bot we already follow. Only the label is read, never message text.
    static func parse(_ label: String) -> (name: String, working: Bool, unread: Bool) {
        var parts = label.components(separatedBy: ", ")
        var w = false, u = false
        while let last = parts.last, parts.count > 1, last == working || last == unread {
            if last == working { w = true } else { u = true }
            parts.removeLast()
        }
        return (parts.joined(separator: ", "), w, u)
    }

    private func readSidebar(_ win: AXUIElement) {
        var labels: [String] = []
        collectButtons(win, 0, &labels)
        // log only when something changes: how many sidebar buttons, and each bot whose label carries a state
        let states = labels.map(Self.parse).filter { $0.working || $0.unread }
            .map { "\($0.name): \([$0.working ? "Working" : nil, $0.unread ? "Unread activity" : nil].compactMap { $0 }.joined(separator: " + "))" }
        let line = "\(labels.count) sidebar buttons" + (states.isEmpty ? ", no bot working or unread" : "; " + states.joined(separator: "; "))
        if line != lastSidebar { dlog("Grok sidebar: " + line); lastSidebar = line }
        var seen: [String: (working: Bool, unread: Bool)] = [:]
        for l in labels {
            let p = Self.parse(l)
            // a bot gets a row only after its first Working, so idle bots don't fill the list
            guard p.working || bots[p.name] != nil else { continue }
            let prev = seen[p.name]
            seen[p.name] = ((prev?.working ?? false) || p.working, (prev?.unread ?? false) || p.unread)
        }
        setAway([])
        for (name, now) in seen {
            let key = profile.keyPrefix + name
            var b = bots[name] ?? Bot()
            let first = bots[name] == nil
            if first {
                // a new row: a quiet first post sets the baseline, so the working post below counts as a sent message
                postBot(key: key, name: name, state: "idle", count: 0, extra: [:])
            }
            if now.working && !b.working {
                b.count += 1
                postBot(key: key, name: name, state: "working", count: b.count, extra: [:])
            } else if !now.working && b.working {
                // done: your turn if it has something new for you, otherwise you're already looking at it
                postBot(key: key, name: name, state: "done", count: b.count, extra: ["tabFocused": !now.unread])
            } else if !now.working && b.unread && !now.unread {
                postBot(key: key, name: name, state: "idle", count: b.count, extra: [:])   // you opened it
            }
            b.working = now.working; b.unread = now.unread
            bots[name] = b
        }
    }

    private func collectButtons(_ el: AXUIElement, _ depth: Int, _ out: inout [String]) {
        if out.count > 400 || depth > 90 { return }
        if Self.str(el, kAXRoleAttribute) == "AXButton" {
            for k in [kAXTitleAttribute, kAXDescriptionAttribute] { if let t = Self.str(el, k), t.count < 120 { out.append(t); break } }
        }
        if let kids = Self.attr(el, kAXChildrenAttribute) as? [AXUIElement] { for k in kids { collectButtons(k, depth + 1, &out) } }
    }

    private func postBot(key: String, name: String, state: String, count: Int, extra: [String: Any]) {
        var update: [String: Any] = ["service": profile.service, "title": name, "userMessageCount": count, "state": state]
        update.merge(extra) { $1 }
        var req = URLRequest(url: Hub.base.appendingPathComponent("api/chat"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["key": key, "surface": "app", "update": update])
        // one after another: the quiet first post must reach the hub before the working one
        let prev = chain
        chain = Task { _ = await prev?.value; _ = try? await URLSession.shared.data(for: req) }
    }
    private var chain: Task<Void, Never>?

    private func setAway(_ keys: Set<String>) {
        guard keys != away else { return }
        away = keys
        dlog("\(profile.name): can't see \(keys.count) chat(s) right now")
        onAway?(keys)
    }

    private func post(key: String, sent: Sent, first: Bool) {
        var update: [String: Any] = ["service": profile.service, "title": sent.title, "userMessageCount": sent.count]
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
    private func walk(_ el: AXUIElement, _ depth: Int, _ s: inout Scan) {
        if s.nodes > 8000 || depth > 90 { return }
        s.nodes += 1
        let role = Self.str(el, kAXRoleAttribute)
        if role == "AXWebArea" && s.web == nil {
            s.web = el
            if let u = Self.attr(el, "AXURL") as? URL { s.chatPath = u.path; s.isChat = profile.isChat(u.path) }
            // the page title is the chat's name, e.g. "Plan the trip - Claude"
            if let t = Self.str(el, kAXTitleAttribute) {
                let name = t.replacingOccurrences(of: profile.titleSuffix, with: "", options: .regularExpression)
                if !name.isEmpty && !profile.name.hasPrefix(name) { s.title = String(name.prefix(120)) }
            }
        }
        if let b = profile.userBubble, let cl = Self.attr(el, "AXDOMClassList") as? [String], cl.contains(b) { s.yours += 1 }
        if role == "AXButton", !s.working {
            for k in [kAXTitleAttribute, kAXDescriptionAttribute] where Self.str(el, k).map(profile.stopLabels.contains) == true { s.working = true }
        }
        if let kids = Self.attr(el, kAXChildrenAttribute) as? [AXUIElement] { for k in kids { walk(k, depth + 1, &s) } }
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
