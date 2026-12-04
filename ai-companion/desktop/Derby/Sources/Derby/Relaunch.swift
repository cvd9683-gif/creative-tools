import AppKit
import SwiftUI

/// The Claude app freezes its accessibility tree on another desktop unless it was opened with three Chromium flags
/// (TESTING §2r, run 5: with them, a reply finishing off-desktop is seen). Derby asks to reopen it once with the
/// flags. It never quits the app on its own, never while a reply is running, and only uses the app's normal quit.
/// Grok Bot stays as it is: the flags don't help it.
@MainActor
final class ClaudeRelaunch: ObservableObject {
    static let bundleId = "com.anthropic.claudefordesktop"
    static let flags = ["--disable-backgrounding-occluded-windows", "--disable-renderer-backgrounding", "--disable-background-timer-throttling"]

    enum Ask: Equatable { case none, ask, reopening, failed }
    @Published private(set) var ask: Ask = .none
    /// A reply is running in the Claude app (its Stop button was last seen): Reopen now waits until it ends.
    @Published private(set) var replyRunning = false
    private var flagged: [pid_t: Bool] = [:]

    /// At most once a day (Cathy, Dec 4): when the banner first shows, and when you press Later, Derby stays quiet
    /// until the next 4 am. Saved, so a restart doesn't ask again.
    static let quietKey = "relaunchQuietUntil"
    private var quietUntil: Date {
        get { UserDefaults.standard.object(forKey: Self.quietKey) as? Date ?? .distantPast }
        set { UserDefaults.standard.set(newValue, forKey: Self.quietKey) }
    }
    static func next4am(after now: Date = Date()) -> Date {
        let cal = Calendar.current
        let today4 = cal.date(bySettingHour: 4, minute: 0, second: 0, of: now)!
        return today4 > now ? today4 : cal.date(byAdding: .day, value: 1, to: today4)!
    }

    /// Called every couple of seconds while Derby runs.
    func check(following: Bool, replyRunning: Bool) {
        self.replyRunning = replyRunning
        guard ask != .reopening, ask != .failed else { return }
        let needed = following && Self.running.map { !hasFlags($0) } == true
        if !needed { ask = .none; return }
        if ask == .ask { return }                       // already showing today: it stays until Reopen or Later
        guard Date() >= quietUntil else { return }      // asked today already, or Later
        quietUntil = Self.next4am()
        ask = .ask
        dlog("asked to reopen the Claude app; next ask after \(quietUntil)")
    }

    /// Later: quiet until the next 4 am, even if Derby restarts.
    func dismiss() { quietUntil = Self.next4am(); ask = .none }

    /// Normal quit (so drafts are saved), wait up to 10 s, then open again with the flags.
    func reopen() {
        guard ask == .ask, !replyRunning, let app = Self.running else { return }
        ask = .reopening
        let url = app.bundleURL
        app.terminate()
        Task { @MainActor in
            for _ in 0..<40 where !app.isTerminated { try? await Task.sleep(for: .milliseconds(250)) }
            guard app.isTerminated, let url else { ask = .failed; return }
            let c = NSWorkspace.OpenConfiguration()
            c.arguments = Self.flags
            c.activates = false
            _ = try? await NSWorkspace.shared.openApplication(at: url, configuration: c)
            dlog("reopened the Claude app with the desktop flags")
            ask = .none
        }
    }

    private static var running: NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleId).first { !$0.isTerminated }
    }

    /// Whether this process was started with the flags. Read once per process (`ps`, the app's own command line).
    private func hasFlags(_ app: NSRunningApplication) -> Bool {
        let pid = app.processIdentifier
        if let known = flagged[pid] { return known }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/ps")
        p.arguments = ["-ww", "-o", "command=", "-p", String(pid)]
        let out = Pipe(); p.standardOutput = out; p.standardError = Pipe()
        guard (try? p.run()) != nil else { return true }   // can't tell: don't ask
        p.waitUntilExit()
        let cmd = String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        let has = Self.flags.allSatisfy(cmd.contains)
        flagged[pid] = has
        return has
    }
}

/// One line at the top of the dropdown while the Claude app needs reopening.
struct RelaunchBar: View {
    @ObservedObject var relaunch: ClaudeRelaunch
    var body: some View {
        switch relaunch.ask {
        case .none: EmptyView()
        case .ask, .reopening:
            VStack(alignment: .leading, spacing: 8) {
                Text("Derby needs to reopen the Claude app once so it can follow chats on other desktops")
                    .font(Fonts.label(12, .bold)).foregroundStyle(Carn.ink)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    if relaunch.ask == .reopening {
                        Text("Reopening…").font(Fonts.label(12)).foregroundStyle(Carn.muted)
                    } else {
                        if !relaunch.replyRunning { Button("Reopen now") { relaunch.reopen() }.buttonStyle(CarnPrimary()) }
                        Button("Later") { relaunch.dismiss() }.buttonStyle(Outline())
                    }
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
        case .failed:
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("The Claude app didn't quit within 10 seconds, so Derby left it open")
                    .font(Fonts.label(12)).foregroundStyle(Carn.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Button("OK") { relaunch.dismiss() }.buttonStyle(CarnQuiet())
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
        }
    }
}
