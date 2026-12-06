import AppKit
import Foundation

/// Talks to the local Derby hub (hub/server.mjs on 127.0.0.1:47800): starts it if nothing is listening,
/// follows its event stream, and can send End / mark seen (the window does this itself through the page).
@MainActor
final class Hub: ObservableObject {
    /// DERBY_PORT runs against a second hub (tests and screenshots without touching the real session).
    static let port = Int(ProcessInfo.processInfo.environment["DERBY_PORT"] ?? "") ?? 47800
    static let base = URL(string: "http://127.0.0.1:\(port)")!

    @Published private(set) var lanes: [Lane] = []
    @Published private(set) var muted = false
    /// Receipts ready to print (held + waiting), by chat name, in the web's order (waiting, then held).
    @Published private(set) var ready: [String] = []
    /// A receipt is open on the hub (not yet Done): it prints at the bottom of the dropdown's main list.
    @Published private(set) var receiptOpen = false
    /// Its chat, for Make a handoff.
    private(set) var receiptLane: String?
    @Published private(set) var projects: [HubState.ProjectRef] = []
    @Published private(set) var handoffIntoClaudeCode = false
    @Published private(set) var connected = false
    /// Claude-app chats Derby can't see right now (ClaudeAppReader): their lanes say so instead of an old state.
    @Published var away: Set<String> = []
    /// Called once per lane that goes working → your turn.
    var onFinish: ((Lane) -> Void)?
    /// Called when the event stream (re)connects, e.g. after the hub restarts.
    var onConnect: (() -> Void)?

    private var child: Process?
    private var stream: Task<Void, Never>?
    private var lastStates: [String: String] = [:]

    /// Where hub/, api/ and extension/ live. DERBY_ROOT overrides; otherwise the copy packed inside Derby.app
    /// (build.sh), so nobody needs the repo; otherwise the ai-companion folder baked into Info.plist.
    let root: URL? = {
        if let env = ProcessInfo.processInfo.environment["DERBY_ROOT"] { return URL(fileURLWithPath: env) }
        if let packed = Hub.packedRoot { return packed }
        if let s = Bundle.main.object(forInfoDictionaryKey: "DerbyRoot") as? String { return URL(fileURLWithPath: s) }
        return nil
    }()

    /// Contents/Resources/derby, if build.sh packed the hub into the app.
    static var packedRoot: URL? {
        guard let r = Bundle.main.resourceURL?.appendingPathComponent("derby"),
              FileManager.default.fileExists(atPath: r.appendingPathComponent("hub/server.mjs").path) else { return nil }
        return r
    }

    func start() {
        Task {
            if await !Self.isUp() { launchHub() }
            follow()
        }
    }

    /// Stops the hub only if this app started it.
    func stop() {
        stream?.cancel()
        if let c = child, c.isRunning { c.terminate() }
    }

    static func isUp() async -> Bool {
        var req = URLRequest(url: base.appendingPathComponent("api/state"))
        req.timeoutInterval = 1
        guard let (_, resp) = try? await URLSession.shared.data(for: req) else { return false }
        return (resp as? HTTPURLResponse)?.statusCode == 200
    }

    /// Node packed in the app, else the Node the user's own shell would run, else the usual install spots. Each candidate must actually run:
    /// a stale Homebrew node can exist but fail to load its libraries.
    nonisolated static func nodePath() -> String? {
        // The Node packed inside Derby.app comes first: then nobody needs Node installed.
        if let packed = Bundle.main.resourceURL?.appendingPathComponent("node").path,
           FileManager.default.isExecutableFile(atPath: packed), run(packed, ["--version"]) != nil { return packed }
        // Apps launched from Finder don't get the shell's PATH (nvm, fnm, asdf…), so ask a login shell first.
        let shell = run("/bin/zsh", ["-lc", "command -v node"])
        for p in [shell, "/opt/homebrew/bin/node", "/usr/local/bin/node"].compactMap({ $0 }) where !p.isEmpty {
            if FileManager.default.isExecutableFile(atPath: p), run(p, ["--version"]) != nil { return p }
        }
        return nil
    }

    /// Runs a program and returns its trimmed output, or nil if it failed.
    nonisolated private static func run(_ exe: String, _ args: [String]) -> String? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: exe)
        p.arguments = args
        let out = Pipe(); p.standardOutput = out; p.standardError = Pipe()
        do { try p.run() } catch { return nil }
        p.waitUntilExit()
        guard p.terminationStatus == 0 else { return nil }
        return String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func launchHub() {
        guard let root, let node = Self.nodePath() else {
            dlog("can't start the hub: \(root == nil ? "no DerbyRoot" : "node not found")")
            return
        }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: node)
        p.arguments = [root.appendingPathComponent("hub/server.mjs").path]
        p.currentDirectoryURL = root
        // A hub on a test port never shares the real ~/.derby: its session file and mac-token go in their own folder.
        // (Dec 3: a test hub on 47899 overwrote the real mac-token, so the real Derby's Allow / Deny were refused.)
        if Self.port != 47800, ProcessInfo.processInfo.environment["DERBY_STATE"] == nil {
            var env = ProcessInfo.processInfo.environment
            env["DERBY_STATE"] = Self.dataDir.appendingPathComponent("session.json").path
            p.environment = env
        }
        let log = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(Self.port == 47800 ? ".derby/hub.log" : ".derby/hub-\(Self.port).log")
        try? FileManager.default.createDirectory(at: log.deletingLastPathComponent(), withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: log.path, contents: nil)
        if let h = try? FileHandle(forWritingTo: log) { p.standardOutput = h; p.standardError = h }
        do { try p.run(); child = p } catch { dlog("hub didn't start: \(error)") }
    }

    /// Follows /api/events (server-sent events; every message is a full snapshot). Reconnects forever.
    private func follow() {
        stream = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    let (bytes, _) = try await URLSession.shared.bytes(from: Self.base.appendingPathComponent("api/events"))
                    for try await line in bytes.lines {
                        guard line.hasPrefix("data: ") else { continue }
                        let data = Data(line.dropFirst(6).utf8)
                        if let snap = try? JSONDecoder().decode(HubState.self, from: data) { self?.apply(snap) }
                    }
                } catch {}
                self?.connected = false
                try? await Task.sleep(for: .seconds(1.5))
            }
        }
    }

    private func apply(_ snap: HubState) {
        if !connected { connected = true; onConnect?() }
        muted = snap.state.muted ?? false
        let ids = (snap.state.waiting ?? []) + (snap.state.held ?? [])
        let names = ids.map { id in snap.state.ended?[id]?.task ?? snap.state.lanes.first { $0.id == id }?.task ?? "Chat" }
        if names != ready { ready = names }
        receiptLane = snap.state.receipt?.laneId
        if receiptOpen != (snap.state.receipt != nil) { receiptOpen = snap.state.receipt != nil }
        projects = snap.projects ?? []
        handoffIntoClaudeCode = snap.settings?.handoffIntoClaudeCode ?? false
        for l in snap.state.lanes {
            if lastStates[l.id] == "working" && l.isYourTurn && l.isRow { onFinish?(l) }
            lastStates[l.id] = l.state
        }
        lanes = snap.state.lanes
    }

    func act(_ action: String, _ args: [Any]) {
        var req = URLRequest(url: Self.base.appendingPathComponent("api/do"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["action": action, "args": args])
        URLSession.shared.dataTask(with: req).resume()
    }

    /// Same as act, but waits (up to 1 s) for the hub to take it: for quitting, when the app won't be around later.
    func actNow(_ action: String, _ args: [Any]) {
        var req = URLRequest(url: Self.base.appendingPathComponent("api/do"))
        req.httpMethod = "POST"
        req.timeoutInterval = 1
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["action": action, "args": args])
        let done = DispatchSemaphore(value: 0)
        URLSession.shared.dataTask(with: req) { _, _, _ in done.signal() }.resume()
        _ = done.wait(timeout: .now() + 1)
    }

    func end(_ lane: Lane) { act("end", [lane.id]) }

    // MARK: projects (hub/projects.mjs)

    private func projectsPost(_ body: [String: Any]) {
        var req = URLRequest(url: Self.base.appendingPathComponent("api/projects"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        URLSession.shared.dataTask(with: req).resume()
    }
    /// Puts a chat in a project, an existing one (id) or a new one (name).
    func assign(_ lane: Lane, projectId: String? = nil, name: String? = nil) {
        var b: [String: Any] = ["action": "assign", "laneId": lane.id]
        if let projectId { b["projectId"] = projectId }
        if let name { b["name"] = name }
        projectsPost(b)
    }
    /// "Start Claude Code with the project's last handoff" (off by default).
    func setHandoffIntoClaudeCode(_ on: Bool) { projectsPost(["action": "setting", "key": "handoffIntoClaudeCode", "value": on]) }

    /// Answers a Claude Code permission prompt from the dropdown. Hub side not built yet (handoff 6.3 hub spec):
    /// until it is, lanes never carry `permission`, so this is never called.
    func answer(_ lane: Lane, _ decision: String) {
        guard let p = lane.permission else { return }
        var req = URLRequest(url: Self.base.appendingPathComponent("api/permission"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        if let token = Self.macToken { req.setValue(token, forHTTPHeaderField: "x-derby-mac") }
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["id": p.id, "decision": decision])
        URLSession.shared.dataTask(with: req).resume()
    }

    /// Where the hub keeps its session and mac-token: ~/.derby, or its own folder for a hub on a test port.
    static var dataDir: URL {
        if let st = ProcessInfo.processInfo.environment["DERBY_STATE"] { return URL(fileURLWithPath: st).deletingLastPathComponent() }
        let home = FileManager.default.homeDirectoryForCurrentUser
        return port == 47800 ? home.appendingPathComponent(".derby") : home.appendingPathComponent(".derby/test-\(port)")
    }

    /// Only the Mac app may answer permissions: it reads a secret the hub writes to ~/.derby/mac-token (mode 600).
    static var macToken: String? {
        let f = Self.dataDir.appendingPathComponent("mac-token")
        return (try? String(contentsOf: f, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Brings the chat's app forward. Derby never clicks or types in it; it only switches to it.
    func open(_ lane: Lane) {
        if lane.isYourTurn { act("seen", [lane.id]) }
        switch lane.place {
        case .terminal:
            if let tty = lane.tty, Self.selectTerminalTab(tty: tty, term: lane.term) { return }
            activate(["com.apple.Terminal", "com.googlecode.iterm2", "dev.warp.Warp-Stable", "com.mitchellh.ghostty"])
        case .app:
            activate([lane.service == "chatgpt" ? "com.openai.chat" : "com.anthropic.claudefordesktop"])
        case .browser:
            if let s = lane.chatUrl, let u = URL(string: s) { NSWorkspace.shared.open(u) }
        }
    }

    /// Brings forward the exact Terminal or iTerm tab running this chat, found by its tty. Only selects the tab;
    /// never types in it. False when the app isn't running, the tab is gone, or macOS refused Automation.
    static func selectTerminalTab(tty: String, term: String?) -> Bool {
        guard tty.range(of: #"^/dev/ttys?\d+$"#, options: .regularExpression) != nil else { return false }
        let script: String
        switch term {
        case "Apple_Terminal":
            guard !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Terminal").isEmpty else { return false }
            script = """
            tell application "Terminal"
              repeat with w in windows
                repeat with t in tabs of w
                  if tty of t is "\(tty)" then
                    set selected of t to true
                    set index of w to 1
                    activate
                    return true
                  end if
                end repeat
              end repeat
            end tell
            return false
            """
        case "iTerm.app":
            guard !NSRunningApplication.runningApplications(withBundleIdentifier: "com.googlecode.iterm2").isEmpty else { return false }
            script = """
            tell application "iTerm2"
              repeat with w in windows
                repeat with t in tabs of w
                  repeat with s in sessions of t
                    if tty of s is "\(tty)" then
                      select w
                      select t
                      select s
                      activate
                      return true
                    end if
                  end repeat
                end repeat
              end repeat
            end tell
            return false
            """
        default:
            return false
        }
        var err: NSDictionary?
        let result = NSAppleScript(source: script)?.executeAndReturnError(&err)
        if let err { NSLog("Derby: couldn't select the terminal tab: \(err)") }
        return result?.booleanValue ?? false
    }

    private func activate(_ bundleIds: [String]) {
        for id in bundleIds {
            if let app = NSRunningApplication.runningApplications(withBundleIdentifier: id).first { app.activate(); return }
        }
    }

    /// Runs hub/install-claude-code-hooks.mjs --write and returns what it printed.
    func connectClaudeCode() -> String { Self.runInstaller(root: root, "--write") }

    /// The installer with --write (add Derby's hooks) or --remove. Safe off the main thread.
    nonisolated static func runInstaller(root: URL?, _ flag: String) -> String {
        guard let root, let node = Self.nodePath() else { return "Couldn't find the Derby folder or Node." }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: node)
        p.arguments = [root.appendingPathComponent("hub/install-claude-code-hooks.mjs").path, flag]
        let out = Pipe(); p.standardOutput = out; p.standardError = out
        do { try p.run() } catch { return "Couldn't run the installer: \(error.localizedDescription)" }
        p.waitUntilExit()
        return String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    }
}
