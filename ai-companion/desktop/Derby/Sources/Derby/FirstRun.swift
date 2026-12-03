import AppKit
import SwiftUI

/// Shown once, the first time Derby runs: Derby for Mac follows Claude Code by itself; web chats need the
/// browser extension. No Chrome Web Store yet (Cathy decides when), so it walks through loading it unpacked, for the
/// default browser only, and watches the hub until the extension says hello.
@MainActor
final class FirstRunModel: ObservableObject {
    @Published var connected = false
    @Published var copied = false
    var onClose: (() -> Void)?
    let browser = Browser.current
    private var poll: Timer?

    static let shownKey = "extensionIntroShown"
    static var shouldShow: Bool {
        (ProcessInfo.processInfo.environment["DERBY_FORCE"] ?? "").hasPrefix("firstrun") || !UserDefaults.standard.bool(forKey: shownKey)
    }

    /// Arc if it's the default browser, otherwise Chrome (the extension doesn't run in Safari).
    struct Browser {
        let name: String, address: String
        static var current: Browser {
            let id = NSWorkspace.shared.urlForApplication(toOpen: URL(string: "https://example.com")!)
                .flatMap { Bundle(url: $0)?.bundleIdentifier }
            return id == "company.thebrowser.Browser" ? Browser(name: "Arc", address: "arc://extensions")
                : Browser(name: "Chrome", address: "chrome://extensions")
        }
    }

    func start() {
        check()
        poll = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
    }

    func close() {
        poll?.invalidate(); poll = nil
        UserDefaults.standard.set(true, forKey: Self.shownKey)
        onClose?()
    }

    /// Connected = the hub heard from the extension in the last 2 minutes (`sources.browser.at`).
    private func check() {
        guard !connected else { return }
        Task { [weak self] in
            guard let (data, _) = try? await URLSession.shared.data(from: Hub.base.appendingPathComponent("api/state")),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let at = ((json["sources"] as? [String: Any])?["browser"] as? [String: Any])?["at"] as? Double,
                  Date().timeIntervalSince1970 * 1000 - at < 120_000 else { return }
            await MainActor.run {
                guard let self, !self.connected else { return }
                self.connected = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in self?.close() }
            }
        }
    }

    func copyAddress() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(browser.address, forType: .string)
        copied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.copied = false }
    }

    /// Chrome's "Load unpacked" picker can't open folders inside an app, so put a copy where it can.
    static var extensionCopy: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Derby/Derby Extension")
    }

    func showFolder(from root: URL?) {
        guard let src = root?.appendingPathComponent("extension") else { return }
        let fm = FileManager.default, dst = Self.extensionCopy
        try? fm.createDirectory(at: dst.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? fm.removeItem(at: dst)
        do { try fm.copyItem(at: src, to: dst) } catch { NSLog("[derby] couldn't copy the extension: \(error)"); return }
        NSWorkspace.shared.activateFileViewerSelecting([dst])
    }
}

struct FirstRunView: View {
    @ObservedObject var model: FirstRunModel
    let root: URL?

    var body: some View {
        let b = model.browser
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("See your web chats too").font(Fonts.wordmark(24)).foregroundStyle(Palette.ink)
                Text("Derby follows ChatGPT and Claude in your browser through a small add-on. It only reads; it never types or sends anything. Takes a minute, once.")
                    .font(Fonts.label(13)).foregroundStyle(Palette.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            step(1, "Open \(b.name)'s extensions page") {
                Button(model.copied ? "Copied" : "Copy the address") { model.copyAddress() }.buttonStyle(Primary())
                    .accessibilityHint("Copies \(b.address)")
                Text("Paste it into \(b.name)'s address bar and press Return.")
            }
            step(2, "Turn on Developer mode") {
                Text("The switch is in the top-right corner of that page.")
            }
            step(3, "Click Load unpacked (top left), then choose the Derby Extension folder") {
                Button("Show the folder") { model.showFolder(from: root) }.buttonStyle(Primary())
                    .accessibilityHint("Opens it in Finder, so you can see what to pick")
            }
            HStack(spacing: 7) {
                Image(systemName: model.connected ? "checkmark.circle.fill" : "circle.dotted")
                    .font(.system(size: 13)).foregroundStyle(model.connected ? Palette.bulb : Palette.inkMuted)
                Text(model.connected ? "Connected. Open a ChatGPT chat and its horse appears." : "Waiting for your browser…")
                    .font(Fonts.label(13, model.connected ? .bold : .regular))
                    .foregroundStyle(model.connected ? Palette.ink : Palette.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if !model.connected { Button("Not now") { model.close() }.buttonStyle(Quiet()) }
            }
            .accessibilityElement(children: .combine)
            Text("Why so many steps? Derby isn't in the Chrome Web Store yet. Once it is, this becomes one button.")
                .font(Fonts.label(11)).foregroundStyle(Palette.inkMuted.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(width: 360, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.black))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
        .onAppear { model.start() }
    }

    private func step<Content: View>(_ n: Int, _ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(n)").font(Fonts.wordmark(17)).foregroundStyle(Palette.bulb).frame(width: 12, alignment: .leading)
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(Fonts.label(13, .bold)).foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                content()
                    .font(Fonts.label(13)).foregroundStyle(Palette.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    struct Primary: ButtonStyle {
        func makeBody(configuration c: Configuration) -> some View {
            c.label.font(Fonts.label(13, .bold)).foregroundStyle(Color.black)
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Palette.bulb.opacity(c.isPressed ? 0.8 : 1)))
        }
    }
    struct Quiet: ButtonStyle {
        func makeBody(configuration c: Configuration) -> some View {
            c.label.font(Fonts.label(13)).foregroundStyle(Palette.inkMuted.opacity(c.isPressed ? 0.7 : 1))
                .padding(.horizontal, 8).padding(.vertical, 7)
        }
    }
}

/// Takes clicks (and focus for the buttons) without pulling Derby to the front.
final class FirstRunPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
