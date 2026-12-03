import AppKit
import SwiftUI
import WebKit

/// The hub page (`/?mac=1`) shown as a sheet inside the dropdown: receipts after End, the handoff editor after
/// Handoff (`&handoff=<lane id>`). One Derby window: there is no separate full window any more (Cathy, Dec 3).
@MainActor
final class WebSheet: NSObject, ObservableObject, WKScriptMessageHandler, WKNavigationDelegate {
    enum Kind: Equatable { case receipt, handoff(String) }
    @Published private(set) var height: CGFloat = 420
    let web: WKWebView
    private var wanted: URL?

    override init() {
        let config = WKWebViewConfiguration()
        let controller = WKUserContentController()
        config.userContentController = controller
        web = WKWebView(frame: NSRect(x: 0, y: 0, width: 460, height: 420), configuration: config)
        super.init()
        controller.add(self, name: "derby")
        web.navigationDelegate = self
        web.setValue(false, forKey: "drawsBackground")
    }

    func load(_ kind: Kind) {
        var c = URLComponents()
        c.path = "/"
        c.queryItems = [URLQueryItem(name: "mac", value: "1")]
        // ?handoff=<lane id> opens the page straight into that chat's handoff editor (hub/page/hub.js)
        if case .handoff(let id) = kind { c.queryItems?.append(URLQueryItem(name: "handoff", value: id)) }
        wanted = c.url(relativeTo: Hub.base)
        if let u = wanted { web.load(URLRequest(url: u)) }
    }

    // The hub may still be starting (or restarting): try again shortly.
    nonisolated func webView(_ w: WKWebView, didFail nav: WKNavigation!, withError error: Error) { retry() }
    nonisolated func webView(_ w: WKWebView, didFailProvisionalNavigation nav: WKNavigation!, withError error: Error) { retry() }
    nonisolated private func retry() {
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            if let self, let u = self.wanted { self.web.load(URLRequest(url: u)) }
        }
    }

    /// The page reports its height so the sheet can fit it.
    nonisolated func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage) {
        MainActor.assumeIsolated {
            if let body = message.body as? [String: Any], let h = body["height"] as? Double, h > 0, abs(CGFloat(h) - height) > 0.5 {
                height = CGFloat(h)
            }
        }
    }
}

struct WebSheetView: NSViewRepresentable {
    let sheet: WebSheet
    func makeNSView(context: Context) -> WKWebView { sheet.web }
    func updateNSView(_ v: WKWebView, context: Context) {}
}
