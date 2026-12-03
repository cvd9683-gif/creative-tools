import AppKit
import SwiftUI

/// Shown once, the first time Derby runs: Derby for Mac follows Claude Code by itself; web chats need the
/// browser extension. No Chrome Web Store yet (Cathy decides when), so the button leads to steps for loading it.
@MainActor
final class FirstRunModel: ObservableObject {
    enum Step { case ask, steps }
    @Published var step: Step = ProcessInfo.processInfo.environment["DERBY_FORCE"] == "firstrun-steps" ? .steps : .ask
    var onClose: (() -> Void)?

    static let shownKey = "extensionIntroShown"
    static var shouldShow: Bool {
        (ProcessInfo.processInfo.environment["DERBY_FORCE"] ?? "").hasPrefix("firstrun") || !UserDefaults.standard.bool(forKey: shownKey)
    }

    func close() {
        UserDefaults.standard.set(true, forKey: Self.shownKey)
        onClose?()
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
        VStack(alignment: .leading, spacing: 12) {
            switch model.step {
            case .ask:
                Text("Want web chats too?").font(Fonts.wordmark(24)).foregroundStyle(Palette.ink)
                Text("Derby already follows Claude Code. Add the browser extension and it follows your ChatGPT, Claude and Grok tabs as well. It only reads those pages.")
                    .font(Fonts.label(13)).foregroundStyle(Palette.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Button("Add the browser extension") { model.step = .steps }.buttonStyle(Primary())
                    Button("Not now") { model.close() }.buttonStyle(Quiet())
                }
            case .steps:
                Text("Add Derby to Chrome or Arc").font(Fonts.wordmark(24)).foregroundStyle(Palette.ink)
                VStack(alignment: .leading, spacing: 8) {
                    step(1, "Click Show the folder. Derby puts a copy of the extension in Finder for you.")
                    step(2, "Open the extensions page: chrome://extensions in Chrome, arc://extensions in Arc.")
                    step(3, "Turn on Developer mode, click Load unpacked and pick the Derby Extension folder.")
                }
                HStack(spacing: 8) {
                    Button("Show the folder") { model.showFolder(from: root) }.buttonStyle(Primary())
                    Button("Done") { model.close() }.buttonStyle(Quiet())
                }
            }
        }
        .padding(18)
        .frame(width: 340, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.black))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(n)").font(Fonts.wordmark(15)).foregroundStyle(Palette.bulb).frame(width: 12, alignment: .leading)
            Text(text).font(Fonts.label(13)).foregroundStyle(Palette.ink).fixedSize(horizontal: false, vertical: true)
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
