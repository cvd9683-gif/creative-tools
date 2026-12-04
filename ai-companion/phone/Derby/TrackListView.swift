import SwiftUI

enum Route: Hashable {
    case track(String)
    case receipt
}

/// Screen 1: every chat on your Mac, one lane each. Lanes keep their order; state never reshuffles them.
/// Live from the relay, or the made-up session with `-demo 1` (then under the Made-up data strip).
struct TrackListView: View {
    @ObservedObject var relay: Relay
    let demo: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var tracks: [Track] { demo ? Sample.tracks : relay.tracks }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if demo { DemoStrip().padding(.bottom, 18) }

                HStack(alignment: .firstTextBaseline) {
                    Text("DERBY")
                        .font(Fonts.sign(44))
                        .foregroundStyle(Palette.ink)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Label(statusLine, systemImage: "laptopcomputer")
                        .font(Fonts.ui(13))
                        .foregroundStyle(Palette.inkMuted)
                }
                .padding(.bottom, 20)

                if tracks.isEmpty {
                    Text(relay.status == .live ? "No chats on your Mac right now. Send a message in Claude, ChatGPT or Grok and it shows up here" : "Waiting for your Mac")
                        .font(Fonts.ui(16))
                        .foregroundStyle(Palette.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(spacing: 12) {
                    ForEach(tracks) { t in
                        NavigationLink(value: Route.track(t.key)) { TrackRow(track: t, reduceMotion: reduceMotion) }
                            .buttonStyle(.plain)
                    }
                }

                if demo {
                    Text("Receipts waiting")
                        .font(Fonts.ui(13, .bold))
                        .foregroundStyle(Palette.inkMuted)
                        .padding(.top, 28)
                        .padding(.bottom, 8)
                    NavigationLink(value: Route.receipt) { ReceiptStub(receipt: Sample.receipt) }
                        .buttonStyle(.plain)
                } else {
                    Button("Unpair this phone") { relay.unpair() }
                        .font(Fonts.ui(14, .bold))
                        .foregroundStyle(Palette.inkMuted)
                        .padding(.top, 32)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(Palette.black)
        .toolbar(.hidden, for: .navigationBar)
    }

    private var statusLine: String {
        if demo { return "Linked to your Mac" }
        switch relay.status {
        case .live: return "Linked to your Mac"
        case .connecting, .unpaired: return "Connecting…"
        case .offline(let why): return why
        }
    }
}

struct TrackRow: View {
    let track: Track
    var reduceMotion = false
    private var yourTurn: Bool { track.state == .yourTurn }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                LaneDot(track: track)
                Text(track.name)
                    .font(Fonts.ui(17, .bold))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Image(systemName: track.place.symbol)
                    .font(.system(size: 15))
                    .foregroundStyle(Palette.inkMuted)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.inkMuted.opacity(0.7))
            }
            HStack(spacing: 8) {
                if yourTurn { StateChip(state: .yourTurn) }
                Text("\(track.service.name) · \(track.stepLine)")
                    .font(Fonts.ui(15))
                    .foregroundStyle(Palette.inkMuted)
                    .lineLimit(1)
            }
            TrackStrip(track: track, reduceMotion: reduceMotion)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).fill(Palette.surface))
        .overlay {
            if yourTurn { RoundedRectangle(cornerRadius: 14).strokeBorder(Palette.bulb, lineWidth: 2.5) }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(track.number), \(track.service.name), \(track.name): \(track.state.word). \(track.stepLine). In \(track.place.spoken(track.service)).")
        .accessibilityHint("Shows where it lives")
    }
}

struct ReceiptStub: View {
    let receipt: Receipt
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "receipt")
                .font(.system(size: 18))
                .foregroundStyle(Palette.ink)
            VStack(alignment: .leading, spacing: 2) {
                Text(receipt.name).font(Fonts.ui(16, .bold)).foregroundStyle(Palette.ink)
                Text("\(receipt.service.name) · ended 3:05 pm").font(Fonts.ui(13)).foregroundStyle(Palette.inkMuted)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Palette.inkMuted.opacity(0.7))
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).strokeBorder(Palette.rule, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Receipt for \(receipt.name), \(receipt.service.name), ended 3:05 pm")
    }
}
