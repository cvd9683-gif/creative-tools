import SwiftUI
import WebKit

/// The real lawn (the hub page in island mode) for the expanded island. Created once and kept loaded, so expanding
/// is instant. The page reports its height; the island grows to fit it.
@MainActor
final class LawnWeb: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
    let view: WKWebView
    var onHeight: ((CGFloat) -> Void)?

    override init() {
        let config = WKWebViewConfiguration()
        let controller = WKUserContentController()
        config.userContentController = controller
        view = WKWebView(frame: NSRect(x: 0, y: 0, width: IslandModel.expandedWidth, height: 300), configuration: config)
        super.init()
        controller.add(self, name: "derby")
        view.setValue(false, forKey: "drawsBackground")   // let the island's black show through
        view.underPageBackgroundColor = .clear
        view.navigationDelegate = self
        reload()
    }

    func reload() {
        view.load(URLRequest(url: URL(string: "/?island=1", relativeTo: Hub.base)!))
    }

    /// The hub may still be starting (or restarting): try again shortly.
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
            if let body = message.body as? [String: Any], let h = body["height"] as? Double, h > 0 { onHeight?(CGFloat(h)) }
        }
    }
}

struct LawnWebView: NSViewRepresentable {
    let web: LawnWeb
    func makeNSView(context: Context) -> WKWebView { web.view }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}
