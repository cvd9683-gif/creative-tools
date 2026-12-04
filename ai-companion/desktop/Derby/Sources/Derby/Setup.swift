import AppKit
import SwiftUI

/// "Set up Derby" (Cathy, Dec 4): for someone who never opens Terminal. Shown once, after the first-run screen, and
/// any time from Settings › Set up Derby. Switches for Claude Code (runs the hook installer), the Claude app and
/// the Grok app (Accessibility is asked for only when one is switched on), and a field for the Claude API key,
/// saved to ~/.derby/anthropic-key, readable only by you. The hub reads that file.
@MainActor
final class SetupModel: ObservableObject {
    static let shownKey = "setupShown"
    static var shouldShow: Bool { !UserDefaults.standard.bool(forKey: shownKey) }

    @Published var claudeCode = SetupModel.hooksInstalled()
    @Published var claudeCodeNote: String?
    @Published var busy = false
    @Published var claudeApp: Bool
    @Published var grokApp: Bool
    @Published var accessAllowed = AppReader.allowed
    @Published var hasKey = SetupModel.keySaved()
    @Published var keyNote: String?
    @Published var key = ""

    var onClose: (() -> Void)?
    var onResize: (() -> Void)?
    let setFollow: (String, Bool) -> Void
    let hooks: (Bool) -> String          // runs the installer (--write / --remove), returns what it printed
    let keyChanged: () -> Void           // the hub picks the new key up (restarts it if Derby started it)
    private var timer: Timer?

    init(following: (String) -> Bool, setFollow: @escaping (String, Bool) -> Void,
         hooks: @escaping (Bool) -> String, keyChanged: @escaping () -> Void) {
        claudeApp = following("claude"); grokApp = following("grok")
        self.setFollow = setFollow; self.hooks = hooks; self.keyChanged = keyChanged
        // notice when Accessibility gets allowed in System Settings
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.accessAllowed != AppReader.allowed else { return }
                self.accessAllowed = AppReader.allowed; self.onResize?()
            }
        }
    }

    var needsAccess: Bool { (claudeApp || grokApp) && !accessAllowed }

    func follow(_ app: String, _ on: Bool) {
        if app == "claude" { claudeApp = on } else { grokApp = on }
        setFollow(app, on)
        onResize?()
    }

    func setClaudeCode(_ on: Bool) {
        busy = true; claudeCodeNote = nil
        let run = hooks
        Task.detached {
            let out = run(on)
            await MainActor.run {
                self.busy = false
                self.claudeCode = SetupModel.hooksInstalled()
                if self.claudeCode == on {
                    self.claudeCodeNote = on ? "Added. Start a new Claude Code session and it shows up." : "Removed from Claude Code."
                } else {
                    self.claudeCodeNote = out.split(separator: "\n").first.map(String.init) ?? "That didn't work."
                }
                self.onResize?()
            }
        }
    }

    func pasteKey() {
        key = (NSPasteboard.general.string(forType: .string) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        saveKey()
    }

    func saveKey() {
        let k = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard k.range(of: #"^sk-ant-[\w-]{20,}$"#, options: .regularExpression) != nil else {
            keyNote = "That doesn't look like a Claude API key. They start with sk-ant-."; onResize?(); return
        }
        do {
            try Self.writeKey(k)
            key = ""; hasKey = true; keyNote = "Saved. Only you can read it."
            keyChanged()
        } catch { keyNote = "Couldn't save it: \(error.localizedDescription)" }
        onResize?()
    }

    func removeKey() {
        try? FileManager.default.removeItem(at: Self.keyFile)
        hasKey = false; keyNote = "Removed."; keyChanged(); onResize?()
    }

    func close() {
        timer?.invalidate()
        UserDefaults.standard.set(true, forKey: Self.shownKey)
        onClose?()
    }

    // MARK: files

    /// Where the hub looks for the key (api/_lib.js KEY_FILE).
    static var keyFile: URL {
        if let f = ProcessInfo.processInfo.environment["DERBY_KEY_FILE"] { return URL(fileURLWithPath: f) }
        return home.appendingPathComponent(".derby/anthropic-key")
    }
    static func keySaved() -> Bool { ((try? String(contentsOf: keyFile, encoding: .utf8)) ?? "").contains("sk-ant-") }

    /// Folder 700, file 600: only your user account can read the key.
    static func writeKey(_ k: String) throws {
        let fm = FileManager.default, dir = keyFile.deletingLastPathComponent()
        try fm.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try? fm.removeItem(at: keyFile)
        guard fm.createFile(atPath: keyFile.path, contents: Data((k + "\n").utf8), attributes: [.posixPermissions: 0o600]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: keyFile.path)
    }

    /// The installer and Node use $HOME, so this does too.
    static var home: URL { URL(fileURLWithPath: ProcessInfo.processInfo.environment["HOME"] ?? NSHomeDirectory()) }
    static func hooksInstalled() -> Bool {
        let f = home.appendingPathComponent(".claude/settings.json")
        return ((try? String(contentsOf: f, encoding: .utf8)) ?? "").contains("claude-code-hook.mjs")
    }
}

struct SetupView: View {
    @ObservedObject var model: SetupModel
    static let width: CGFloat = 380

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Set up Derby").font(Fonts.wordmark(24)).foregroundStyle(Carn.ink)
                Text("Pick what Derby follows. You can change this later: right-click the pill, then Settings.")
                    .font(Fonts.label(13)).foregroundStyle(Carn.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: 12) {
                row("Claude Code", "Your chats in Terminal. Adds Derby to Claude Code's settings.",
                    on: model.claudeCode, busy: model.busy) { model.setClaudeCode($0) }
                if let n = model.claudeCodeNote { note(n) }
                row("Claude app", "Chats in the Claude desktop app.", on: model.claudeApp) { model.follow("claude", $0) }
                row("Grok app", "Chats in the Grok desktop app.", on: model.grokApp) { model.follow("grok", $0) }
                if model.needsAccess {
                    VStack(alignment: .leading, spacing: 6) {
                        note("To read these apps, Derby needs Accessibility. Turn on Derby in System Settings › Privacy & Security › Accessibility. It only reads; it never clicks or types.")
                        Button("Open Accessibility settings") {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                        }
                        .buttonStyle(FirstRunView.Link())
                    }
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Claude API key").font(Fonts.label(13, .bold)).foregroundStyle(Carn.ink)
                Text("For handoffs and shorter-prompt ideas. Calls go from this Mac to Claude with your key, and you pay for them.")
                    .font(Fonts.label(12)).foregroundStyle(Carn.muted)
                    .fixedSize(horizontal: false, vertical: true)
                if model.hasKey {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Carn.turf).font(.system(size: 13))
                        Text("Key saved").font(Fonts.label(13)).foregroundStyle(Carn.ink)
                        Spacer(minLength: 0)
                        Button("Remove") { model.removeKey() }.buttonStyle(FirstRunView.Quiet())
                    }
                } else {
                    HStack(spacing: 8) {
                        SecureField("Claude API key", text: $model.key, prompt: Text(""))
                            .textFieldStyle(.plain)
                            .font(Fonts.label(13)).foregroundStyle(Carn.ink)
                            .background(alignment: .leading) {
                                if model.key.isEmpty {
                                    Text("Paste your Claude API key").font(Fonts.label(13)).foregroundStyle(Carn.muted)
                                        .allowsHitTesting(false).accessibilityHidden(true)
                                }
                            }
                            .padding(.horizontal, 10).padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Carn.raised))
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Carn.ink, lineWidth: 1.5))
                            .onSubmit { model.saveKey() }
                        Button("Paste") { model.pasteKey() }.buttonStyle(Outline())
                            .accessibilityHint("Saves the key you copied")
                    }
                }
                if let n = model.keyNote { note(n) }
            }
            HStack {
                Spacer()
                Button("Done") { model.close() }.buttonStyle(FirstRunView.Primary())
            }
        }
        .padding(18)
        .frame(width: Self.width, alignment: .leading)
        .padding(.top, 14)
        .overlay(alignment: .top) { Awning() }
        .background(Carn.paper)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Carn.ink, lineWidth: 2))
    }

    private func row(_ title: String, _ detail: String, on: Bool, busy: Bool = false, set: @escaping (Bool) -> Void) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Fonts.label(13, .bold)).foregroundStyle(Carn.ink)
                Text(detail).font(Fonts.label(12)).foregroundStyle(Carn.muted).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if busy { ProgressView().controlSize(.small) }
            Toggle(title, isOn: Binding(get: { on }, set: set))
                .labelsHidden().toggleStyle(CarnSwitch()).disabled(busy)
        }
        .accessibilityElement(children: .combine)
    }

    private func note(_ s: String) -> some View {
        Text(s).font(Fonts.label(12)).foregroundStyle(Carn.muted).fixedSize(horizontal: false, vertical: true)
    }
}

/// A switch that reads on paper: ink edge, turf when on.
struct CarnSwitch: ToggleStyle {
    func makeBody(configuration c: Configuration) -> some View {
        Button { c.isOn.toggle() } label: {
            ZStack(alignment: c.isOn ? .trailing : .leading) {
                Capsule().fill(c.isOn ? Carn.turf : Carn.sunk)
                    .overlay(Capsule().strokeBorder(Carn.ink, lineWidth: 2))
                Circle().fill(Carn.raised).overlay(Circle().strokeBorder(Carn.ink, lineWidth: 2))
                    .frame(width: 20, height: 20).padding(2)
            }
            .frame(width: 42, height: 24)
        }
        .buttonStyle(.plain)
        .accessibilityValue(c.isOn ? "On" : "Off")
    }
}
