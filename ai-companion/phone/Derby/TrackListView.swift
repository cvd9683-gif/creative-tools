import SwiftUI

enum Route: Hashable {
    case track(Int)
    case receipt
}

/// Screen 1: every chat on your Mac, one lane each. Lanes keep their order; state never reshuffles them.
struct TrackListView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                DemoStrip().padding(.bottom, 18)

                HStack(alignment: .firstTextBaseline) {
                    Text("DERBY")
                        .font(Fonts.sign(44))
                        .foregroundStyle(Palette.ink)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Label("Linked to your Mac", systemImage: "laptopcomputer")
                        .font(Fonts.ui(13))
                        .foregroundStyle(Palette.inkMuted)
                }
                .padding(.bottom, 20)

                VStack(spacing: 12) {
                    ForEach(Sample.tracks) { t in
                        NavigationLink(value: Route.track(t.id)) { TrackRow(track: t) }
                            .buttonStyle(.plain)
                    }
                }

                Text("Receipts waiting")
                    .font(Fonts.ui(13, .bold))
                    .foregroundStyle(Palette.inkMuted)
                    .padding(.top, 28)
                    .padding(.bottom, 8)

                NavigationLink(value: Route.receipt) { ReceiptStub(receipt: Sample.receipt) }
                    .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(Palette.black)
        .toolbar(.hidden, for: .navigationBar)
    }
}

struct TrackRow: View {
    let track: Track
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
                Text("\(track.service.name) · \(track.step)")
                    .font(Fonts.ui(15))
                    .foregroundStyle(Palette.inkMuted)
                    .lineLimit(1)
            }
            TrackStrip(track: track)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).fill(Palette.surface))
        .overlay {
            if yourTurn { RoundedRectangle(cornerRadius: 14).strokeBorder(Palette.bulb, lineWidth: 2.5) }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(track.id), \(track.service.name), \(track.name): \(track.state.word). \(track.step). In \(track.place.spoken(track.service)).")
        .accessibilityHint("Shows where it lives and its checklist")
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
