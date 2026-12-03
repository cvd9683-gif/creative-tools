import AppKit
import SwiftUI

/// Shown once, the first time Derby runs, and only if the extension isn't already there: Derby for Mac follows
/// Claude Code by itself; web chats need the browser extension. No Chrome Web Store yet (Cathy decides when), so it
/// walks through loading it unpacked, for the default browser only, and watches the hub until the extension says hello.
@MainActor
final class FirstRunModel: ObservableObject {
    @Published var connected = false
    @Published var copied = false
    /// Safari or Firefox is the default: a calm "can't see chats there yet" until you pick a browser that can.
    @Published var browser: Browser?
    var onClose: (() -> Void)?
    var onResize: (() -> Void)?
    let defaultBrowserName: String
    private var poll: Timer?

    init() {
        let def = Browser.defaultBundleId
        browser = Browser.all.first { $0.bundleId == def }
        defaultBrowserName = def == "org.mozilla.firefox" ? "Firefox" : "Safari"
        if let f = ProcessInfo.processInfo.environment["DERBY_FORCE"], f.hasPrefix("firstrun-") {
            // test switches: firstrun-safari, firstrun-edge, firstrun-brave …
            let want = String(f.dropFirst("firstrun-".count))
            browser = Browser.all.first { $0.name.lowercased() == want }
        }
    }

    static let shownKey = "extensionIntroShown"
    static var forced: Bool { (ProcessInfo.processInfo.environment["DERBY_FORCE"] ?? "").hasPrefix("firstrun") }
    static var shouldShow: Bool { forced || !UserDefaults.standard.bool(forKey: shownKey) }

    // MARK: browsers

    /// Chromium browsers the extension runs in, each with its own extensions page.
    struct Browser: Equatable {
        let name: String, bundleId: String, address: String
        /// Where its profiles keep "Secure Preferences", under ~/Library/Application Support.
        let dataDir: String
        /// Where the Developer mode switch is on its extensions page.
        let devModeWhere: String

        static let all = [
            Browser(name: "Arc", bundleId: "company.thebrowser.Browser", address: "arc://extensions", dataDir: "Arc/User Data", devModeWhere: "The switch is in the top-right corner of that page."),
            // Dia's own scheme isn't checked (not installed here); Chromium browsers also answer to chrome://
            Browser(name: "Dia", bundleId: "company.thebrowser.dia", address: "chrome://extensions", dataDir: "Dia/User Data", devModeWhere: "The switch is in the top-right corner of that page."),
            Browser(name: "Chrome", bundleId: "com.google.Chrome", address: "chrome://extensions", dataDir: "Google/Chrome", devModeWhere: "The switch is in the top-right corner of that page."),
            Browser(name: "Edge", bundleId: "com.microsoft.edgemac", address: "edge://extensions", dataDir: "Microsoft Edge", devModeWhere: "The switch is in the left sidebar of that page."),
            Browser(name: "Brave", bundleId: "com.brave.Browser", address: "brave://extensions", dataDir: "BraveSoftware/Brave-Browser", devModeWhere: "The switch is in the top-right corner of that page."),
        ]

        static var defaultBundleId: String? {
            NSWorkspace.shared.urlForApplication(toOpen: URL(string: "https://example.com")!).flatMap { Bundle(url: $0)?.bundleIdentifier }
        }
        var isInstalled: Bool { NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) != nil }
    }

    /// "Use Chrome or Arc instead": the first of the two that's installed (Chrome if neither is).
    func useChromeOrArc() {
        let arc = Browser.all[0], chrome = Browser.all[2]
        browser = arc.isInstalled ? arc : chrome
        onResize?()
    }

    // MARK: is it already there?

    /// The extension is already set up if the hub has heard from it, or a browser profile lists an unpacked
    /// extension named Derby. Reads only extension paths and their manifest names, nothing else in the profile.
    static func alreadyInstalled() async -> Bool {
        if let json = try? await hubState(),
           ((json["sources"] as? [String: Any])?["browser"] as? [String: Any])?["at"] is Double { return true }
        return await Task.detached { profileHasDerby() }.value
    }

    nonisolated static func profileHasDerby() -> Bool {
        let fm = FileManager.default
        let support = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        for b in Browser.all {
            let root = support.appendingPathComponent(b.dataDir)
            guard let profiles = try? fm.contentsOfDirectory(atPath: root.path) else { continue }
            for p in profiles {
                for file in ["Secure Preferences", "Preferences"] {
                    let url = root.appendingPathComponent(p).appendingPathComponent(file)
                    guard let data = try? Data(contentsOf: url),
                          let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                          let settings = (json["extensions"] as? [String: Any])?["settings"] as? [String: Any] else { continue }
                    for case let ext as [String: Any] in settings.values {
                        guard let path = ext["path"] as? String, path.hasPrefix("/") else { continue }
                        let manifest = URL(fileURLWithPath: path).appendingPathComponent("manifest.json")
                        if let m = try? Data(contentsOf: manifest),
                           let mj = try? JSONSerialization.jsonObject(with: m) as? [String: Any],
                           mj["name"] as? String == "Derby" { return true }
                    }
                }
            }
        }
        return false
    }

    private static func hubState() async throws -> [String: Any]? {
        let (data, _) = try await URLSession.shared.data(from: Hub.base.appendingPathComponent("api/state"))
        return try JSONSerialization.jsonObject(with: data) as? [String: Any]
    }

    // MARK: live status

    func start() {
        guard poll == nil else { return }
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
        guard !connected, browser != nil else { return }
        Task { [weak self] in
            guard let json = try? await Self.hubState(),
                  let at = ((json["sources"] as? [String: Any])?["browser"] as? [String: Any])?["at"] as? Double,
                  Date().timeIntervalSince1970 * 1000 - at < 120_000 else { return }
            await MainActor.run {
                guard let self, !self.connected else { return }
                self.connected = true
                self.onResize?()
                DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in self?.close() }
            }
        }
    }

    func copyAddress() {
        guard let b = browser else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(b.address, forType: .string)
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
    static let width: CGFloat = 360

    var body: some View {
        Group {
            if let b = model.browser { steps(b) } else { unsupported }
        }
        .padding(18)
        .frame(width: Self.width, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.black))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
        .onAppear { model.start() }
    }

    /// Safari or Firefox: nothing to install there yet, and nothing is wrong.
    private var unsupported: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Derby can't see chats in \(model.defaultBrowserName) yet").font(Fonts.wordmark(24)).foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("Your Claude Code and Claude app chats still show up.")
                .font(Fonts.label(13)).foregroundStyle(Palette.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button("Use Chrome or Arc instead") { model.useChromeOrArc() }.buttonStyle(Link())
                Spacer(minLength: 0)
                Button("Not now") { model.close() }.buttonStyle(Quiet())
            }
        }
    }

    private func steps(_ b: FirstRunModel.Browser) -> some View {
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
                Text(b.devModeWhere)
            }
            step(3, "Click Load unpacked (top left)") {
                Text("A window opens. Make sure it shows the Derby Extension folder, then click Select. Don't open any of the files inside.")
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
    struct Link: ButtonStyle {
        func makeBody(configuration c: Configuration) -> some View {
            c.label.font(Fonts.label(13, .bold)).foregroundStyle(Palette.bulb.opacity(c.isPressed ? 0.7 : 1))
                .underline().padding(.vertical, 7)
        }
    }
}

/// Measures a SwiftUI view at a fixed width, so text that wraps at that width is counted. NSHostingView's
/// fittingSize can measure at the text's natural (one-line) width instead, which cut off the bottom of the panel.
@MainActor
func heightAt<V: View>(_ width: CGFloat, _ view: V) -> CGFloat {
    let c = NSHostingController(rootView: view)
    return ceil(c.sizeThatFits(in: CGSize(width: width, height: 10_000)).height)
}

/// Takes clicks (and focus for the buttons) without pulling Derby to the front.
final class FirstRunPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
