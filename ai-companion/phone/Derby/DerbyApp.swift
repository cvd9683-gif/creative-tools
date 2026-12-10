import SwiftUI

/// Derby for iPhone: your Mac's chats as tracks, live from the Derby relay. View-only.
@main
struct DerbyApp: App {
    init() { Fonts.register() }

    var body: some Scene {
        WindowGroup { RootView() }
    }
}

struct RootView: View {
    @StateObject private var relay = Relay()
    @Environment(\.scenePhase) private var phase
    /// `-demo 1`: the made-up gig-poster session, for screenshots. `-screen track1` … `track4` or `-screen receipt`
    /// opens that screen of it.
    private let demo = UserDefaults.standard.bool(forKey: "demo")
    @State private var path: [Route] = {
        let screen = UserDefaults.standard.string(forKey: "screen") ?? ""
        if screen == "receipt" { return [.receipt] }
        if screen.hasPrefix("track"), let n = Int(screen.dropFirst(5)) { return [.track("sample-\(n)")] }
        return []
    }()

    var body: some View {
        Group {
            if !demo && relay.status == .unpaired {
                PairingView(relay: relay)
            } else {
                NavigationStack(path: $path) {
                    Group {
                        // `-layout list` brings back the one-lane-per-chat list (the backup layout)
                        if UserDefaults.standard.string(forKey: "layout") == "list" { TrackListView(relay: relay, demo: demo) }
                        else { HomeView(relay: relay, demo: demo) }
                    }
                        .navigationDestination(for: Route.self) { route in
                            switch route {
                            case .track(let key):
                                if let t = (demo ? Sample.tracks : relay.tracks).first(where: { $0.key == key }) {
                                    TrackDetailView(track: t, demo: demo)
                                } else {
                                    Text("This chat has ended on your Mac").font(Fonts.ui(17)).foregroundStyle(Palette.inkMuted)
                                }
                            case .receipt:
                                ReceiptView(receipt: Sample.receipt)
                            }
                        }
                }
            }
        }
        .tint(Palette.ink)
        .preferredColorScheme(.dark)
        // long-poll only while the app is open
        .onChange(of: phase, initial: true) { _, p in if p == .active { relay.start() } else { relay.stop() } }
        .onChange(of: relay.status) { _, s in if s == .unpaired { path = [] } }
    }
}
