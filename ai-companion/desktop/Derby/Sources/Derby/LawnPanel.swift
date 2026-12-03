import AppKit
import WebKit

/// The full Derby window: the hub page (`/?mac=1`) with everything on it (lawn, receipts, status line, End session).
/// A floating panel that doesn't activate Derby when it appears. It can take keyboard focus once you click into it,
/// so receipts and the consent sheet work.
final class LawnPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class LawnWindow: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
    static let width: CGFloat = 504
    let panel: LawnPanel
    let web: WKWebView
    private(set) var contentHeight: CGFloat = 360
    var onHeight: (() -> Void)?

    override init() {
        let config = WKWebViewConfiguration()
        let controller = WKUserContentController()
        config.userContentController = controller
        web = WKWebView(frame: NSRect(x: 0, y: 0, width: Self.width, height: 360), configuration: config)
        panel = LawnPanel(contentRect: NSRect(x: 0, y: 0, width: Self.width, height: 360), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        super.init()
        controller.add(self, name: "derby")
        web.navigationDelegate = self
        web.autoresizingMask = [.width, .height]

        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.acceptsMouseMovedEvents = true
        let box = NSView(frame: panel.contentLayoutRect)
        box.wantsLayer = true
        box.layer?.cornerRadius = 14
        box.layer?.cornerCurve = .continuous
        box.layer?.masksToBounds = true
        web.frame = box.bounds
        box.addSubview(web)
        panel.contentView = box
        reload()
    }

    func reload() { web.load(URLRequest(url: URL(string: "/?mac=1", relativeTo: Hub.base)!)) }

    /// Opens the page at a chat's handoff. The page needs to act on `handoff=<lane id>` (hub/page/hub.js, cloud
    /// session); until it does, this just shows the full window.
    func load(handoff id: String) {
        var c = URLComponents(string: "/?mac=1")!
        c.queryItems = [URLQueryItem(name: "mac", value: "1"), URLQueryItem(name: "handoff", value: id)]
        web.load(URLRequest(url: c.url(relativeTo: Hub.base)!))
    }

    var isShown: Bool { panel.isVisible && panel.alphaValue > 0.01 }

    func show(at frame: NSRect, animate: Bool) {
        panel.setFrame(frame, display: true)
        guard !panel.isVisible else { return }
        panel.alphaValue = animate ? 0 : 1
        panel.orderFrontRegardless()
        if animate {
            NSAnimationContext.runAnimationGroup { $0.duration = 0.14; panel.animator().alphaValue = 1 }
        }
    }

    func hide(animate: Bool) {
        guard panel.isVisible else { return }
        if panel.isKeyWindow { panel.resignKey() }
        if !animate { panel.orderOut(nil); return }
        NSAnimationContext.runAnimationGroup({ $0.duration = 0.12; panel.animator().alphaValue = 0 }) { [panel] in
            MainActor.assumeIsolated { if panel.alphaValue < 0.01 { panel.orderOut(nil) } }
        }
    }

    // The hub may still be starting (or restarting): try again shortly.
    nonisolated func webView(_ w: WKWebView, didFail nav: WKNavigation!, withError error: Error) { retry() }
    nonisolated func webView(_ w: WKWebView, didFailProvisionalNavigation nav: WKNavigation!, withError error: Error) { retry() }
    nonisolated private func retry() {
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            self?.reload()
        }
    }

    nonisolated func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage) {
        MainActor.assumeIsolated {
            if let body = message.body as? [String: Any], let h = body["height"] as? Double, h > 0, abs(CGFloat(h) - contentHeight) > 0.5 {
                contentHeight = CGFloat(h)
                onHeight?()
            }
        }
    }
}
