import AppKit
import SwiftUI

/// "Set up Derby" (Cathy, Dec 4): for someone who never opens Terminal. Shown once, after the first-run screen, and
/// any time from Settings › Set up Derby. Switches for Claude Code (runs the hook installer), the Claude app and
/// the Grok app (Accessibility is asked for only when one is switched on). No API key: handoffs are free without
/// one (Cathy, Dec 4).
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

    var onClose: (() -> Void)?
    var onResize: (() -> Void)?
    let setFollow: (String, Bool) -> Void
    let hooks: (Bool) -> String          // runs the installer (--write / --remove), returns what it printed
    private var timer: Timer?

    init(following: (String) -> Bool, setFollow: @escaping (String, Bool) -> Void,
         hooks: @escaping (Bool) -> String) {
        claudeApp = following("claude"); grokApp = following("grok")
        self.setFollow = setFollow; self.hooks = hooks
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

    func close() {
        timer?.invalidate()
        UserDefaults.standard.set(true, forKey: Self.shownKey)
        onClose?()
    }

    // MARK: files

    /// The installer and Node use $HOME, so this does too.
    static var home: URL { URL(fileURLWithPath: ProcessInfo.processInfo.environment["HOME"] ?? NSHomeDirectory()) }
    static func hooksInstalled() -> Bool {
        let f = home.appendingPathComponent(".claude/settings.json")
        // both: an install from before Allow / Deny has only the tracking hook, so rows never offered Allow / Deny
        // (TEST-PLAN 4.1 failed Dec 4). Then Claude Code shows as off here, and turning it on adds the missing one.
        let text = (try? String(contentsOf: f, encoding: .utf8)) ?? ""
        return text.contains("claude-code-hook.mjs") && text.contains("claude-code-permission.mjs")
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
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Carn.line, lineWidth: 2))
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
                    .overlay(Capsule().strokeBorder(Carn.line, lineWidth: 2))
                Circle().fill(Carn.raised).overlay(Circle().strokeBorder(Carn.line, lineWidth: 2))
                    .frame(width: 20, height: 20).padding(2)
            }
            .frame(width: 42, height: 24)
        }
        .buttonStyle(.plain)
        .accessibilityValue(c.isOn ? "On" : "Off")
    }
}
