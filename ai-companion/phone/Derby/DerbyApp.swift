import SwiftUI

/// Derby for iPhone, first mockup: made-up data, view-only, no relay yet.
@main
struct DerbyApp: App {
    init() { Fonts.register() }

    var body: some Scene {
        WindowGroup { RootView() }
    }
}

struct RootView: View {
    /// For screenshots: launch with `-screen track1` … `track4`, or `-screen receipt`, to open that screen.
    @State private var path: [Route] = {
        let screen = UserDefaults.standard.string(forKey: "screen") ?? ""
        if screen == "receipt" { return [.receipt] }
        if screen.hasPrefix("track"), let n = Int(screen.dropFirst(5)) { return [.track(n)] }
        return []
    }()

    var body: some View {
        NavigationStack(path: $path) {
            TrackListView()
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .track(let n):
                        if let t = Sample.tracks.first(where: { $0.id == n }) { TrackDetailView(track: t) }
                    case .receipt:
                        ReceiptView(receipt: Sample.receipt)
                    }
                }
        }
        .tint(Palette.ink)
        .preferredColorScheme(.dark)
    }
}
