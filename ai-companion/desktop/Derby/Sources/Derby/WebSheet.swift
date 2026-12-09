import AppKit
import SwiftUI
import WebKit

/// The hub page (`/?mac=1`) inside the dropdown. Two uses, each with its own web view (DropdownModel), so going back
/// from a handoff doesn't reload the receipt or replay its print (Cathy, Dec 4 5:57 PM recording):
/// - the receipt, printed at the bottom of the main list under the rows (`&receipt=1`: everything but the receipt is
///   hidden by a style the Mac app adds, so hub/page stays as it is; Cathy, Dec 4)
/// - the handoff editor, as a sheet (`&handoff=<lane id>`), from a row's Handoff or the receipt's Make a handoff.
@MainActor
final class WebSheet: NSObject, ObservableObject, WKScriptMessageHandler, WKNavigationDelegate {
    enum Kind: Equatable { case receipt, handoff(String) }
    @Published private(set) var height: CGFloat = 420
    /// The page has drawn and sent its first height since the last load (hub/page/hub.js keeps a ?mac=1 page hidden
    /// and quiet until then). Until it's true the dropdown keeps showing what it showed before: no empty frame.
    @Published private(set) var ready = false
    /// The load not yet committed: a height from the old page in that moment mustn't count as the new one's.
    private var pending: ObjectIdentifier?
    let web: WKWebView
    private var wanted: URL?
    private(set) var shown: Kind?
    /// The receipt's Make a handoff was pressed (the Mac opens the editor as a sheet).
    var onMakeHandoff: (() -> Void)?
    /// The handoff editor closed (Download, Close, Esc, Cancel; hub/page/hub.js `handoffClosed`): back to the list.
    var onHandoffClosed: (() -> Void)?

    /// Receipt-only mode: hide the lanes, status and notes the page also draws; Make a handoff goes to the Mac.
    private static let receiptOnly = """
    if (new URLSearchParams(location.search).has("receipt")) {
      const st = document.createElement("style");
      st.textContent = `
        body.mac { padding: 0 0 10px !important; }
        #foot, #note, #widget > :not(.widget-wrap), #widget .widget-wrap > :not(.receipt) { display: none !important; }
        #widget .widget-wrap > .receipt { margin-top: 0 !important; }`;
      document.documentElement.appendChild(st);
      document.addEventListener("click", (e) => {
        const b = e.target.closest && e.target.closest(".receipt button");
        if (b && b.textContent.trim() === "Make a handoff") {
          e.stopPropagation(); e.preventDefault();
          window.webkit.messageHandlers.derby.postMessage({ makeHandoff: true });
        }
      }, true);
    }
    """

    override init() {
        let config = WKWebViewConfiguration()
        let controller = WKUserContentController()
        config.userContentController = controller
        controller.addUserScript(WKUserScript(source: Self.receiptOnly, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        web = FirstClickWebView(frame: NSRect(x: 0, y: 0, width: 460, height: 420), configuration: config)
        super.init()
        controller.add(self, name: "derby")
        web.navigationDelegate = self
        web.setValue(false, forKey: "drawsBackground")
    }

    /// Loads the page for this use, unless it's already showing it.
    func show(_ kind: Kind) { if shown != kind { load(kind) } }
    /// Nothing showing: the next show loads fresh, even the same chat's handoff again (its editor closed itself).
    func forget() { shown = nil }

    func load(_ kind: Kind) {
        shown = kind
        var c = URLComponents()
        c.path = "/"
        c.queryItems = [URLQueryItem(name: "mac", value: "1")]
        if kind == .receipt { c.queryItems?.append(URLQueryItem(name: "receipt", value: "1")) }
        // ?handoff=<lane id> opens the page straight into that chat's handoff editor (hub/page/hub.js)
        if case .handoff(let id) = kind { c.queryItems?.append(URLQueryItem(name: "handoff", value: id)) }
        wanted = c.url(relativeTo: Hub.base)
        ready = false
        if let u = wanted { pending = web.load(URLRequest(url: u)).map(ObjectIdentifier.init) }
    }

    nonisolated func webView(_ w: WKWebView, didCommit nav: WKNavigation!) {
        let id = nav.map(ObjectIdentifier.init)
        MainActor.assumeIsolated { if id == pending { pending = nil } }
    }

    // The hub may still be starting (or restarting): try again shortly.
    nonisolated func webView(_ w: WKWebView, didFail nav: WKNavigation!, withError error: Error) { retry() }
    nonisolated func webView(_ w: WKWebView, didFailProvisionalNavigation nav: WKNavigation!, withError error: Error) { retry() }
    nonisolated private func retry() {
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            if let self, let u = self.wanted { self.pending = self.web.load(URLRequest(url: u)).map(ObjectIdentifier.init) }
        }
    }

    /// The page reports its height so the sheet can fit it.
    nonisolated func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage) {
        MainActor.assumeIsolated {
            if let body = message.body as? [String: Any], body["makeHandoff"] != nil { onMakeHandoff?(); return }
            if let body = message.body as? [String: Any], body["handoffClosed"] != nil {
                if case .handoff = shown { onHandoffClosed?() }
                return
            }
            if let body = message.body as? [String: Any], let h = body["height"] as? Double, h > 0, pending == nil {
                if abs(CGFloat(h) - height) > 0.5 { height = CGFloat(h) }
                if !ready { ready = true }   // after the height, so the swap already has the right size
            }
        }
    }
}

struct WebSheetView: NSViewRepresentable {
    let sheet: WebSheet
    func makeNSView(context: Context) -> WKWebView { sheet.web }
    func updateNSView(_ v: WKWebView, context: Context) {}
}

/// The dropdown is a panel that isn't focused until you click it: without this, the first click on Done or Make a
/// handoff only focused the panel and did nothing (Dec 4).
final class FirstClickWebView: WKWebView {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
