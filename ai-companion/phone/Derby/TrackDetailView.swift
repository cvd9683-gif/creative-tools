import SwiftUI

/// Screen 2: one track opened. Its state and where it lives on the Mac (and the checklist, in the made-up session). View-only.
struct TrackDetailView: View {
    let track: Track
    var demo = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if demo { DemoStrip().padding(.bottom, 20) }

                TrackStrip(track: track, height: 44, reduceMotion: reduceMotion)
                    .padding(.bottom, 20)

                HStack(spacing: 10) {
                    LaneDot(track: track, size: 28)
                    Text(track.name)
                        .font(Fonts.ui(26, .bold))
                        .foregroundStyle(Palette.ink)
                        .accessibilityAddTraits(.isHeader)
                }
                .padding(.bottom, 10)

                HStack(spacing: 8) {
                    StateChip(state: track.state)
                    Text(track.service.name)
                        .font(Fonts.ui(15))
                        .foregroundStyle(Palette.inkMuted)
                }
                .padding(.bottom, 12)

                Text(stepLine)
                    .font(Fonts.ui(17))
                    .foregroundStyle(Palette.ink)
                    .padding(.bottom, 28)

                sectionLabel("Where it lives")
                HStack(spacing: 12) {
                    Image(systemName: track.place.symbol)
                        .font(.system(size: 18))
                        .foregroundStyle(Palette.ink)
                        .frame(width: 40, height: 40)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Palette.surfaceRaised))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.place.spoken(track.service).capitalizedFirst)
                            .font(Fonts.ui(16, .bold))
                            .foregroundStyle(Palette.ink)
                        if let d = track.detail {
                            Text(d).font(Fonts.mono(13)).foregroundStyle(Palette.inkMuted)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
                .padding(.bottom, 28)

                if let title = track.checklistTitle, !track.checklist.isEmpty {
                    sectionLabel(title)
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(track.checklist) { item in ChecklistRow(item: item) }
                    }
                    .padding(.bottom, 28)
                }

                if track.state == .working {
                    Text("The further the horse, the longer it has been working. It can't tell how close the reply is to done.")
                        .font(Fonts.ui(13))
                        .foregroundStyle(Palette.inkMuted)
                        .padding(.bottom, 10)
                }
                Text("View-only. Open, Allow and End are on your Mac.")
                    .font(Fonts.ui(13))
                    .foregroundStyle(Palette.inkMuted)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(Palette.black)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Palette.black, for: .navigationBar)
    }

    private var stepLine: String {
        switch track.state {
        case .yourTurn: return "Reply ready. It's your turn."
        case .working: return "\(track.step ?? "Working")…"
        case .idle: return "Waiting for your next prompt."
        case .unreadable: return "Derby can't read this chat right now."
        }
    }

    private func sectionLabel(_ s: String) -> some View {
        Text(s)
            .font(Fonts.ui(13, .bold))
            .foregroundStyle(Palette.inkMuted)
            .padding(.bottom, 10)
            .accessibilityAddTraits(.isHeader)
    }
}

struct ChecklistRow: View {
    let item: ChecklistItem
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Group {
                switch item.status {
                case .done: Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.ink)
                case .now: Image(systemName: "circle.inset.filled").foregroundStyle(Palette.bulb)
                case .pending: Image(systemName: "circle").foregroundStyle(Palette.inkMuted)
                }
            }
            .font(.system(size: 17))
            Text(item.text)
                .font(Fonts.ui(16, item.status == .now ? .bold : .regular))
                .foregroundStyle(item.status == .pending ? Palette.inkMuted : Palette.ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.text): \(item.status == .done ? "done" : item.status == .now ? "now" : "not started")")
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
