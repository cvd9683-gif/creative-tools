import SwiftUI

/// Screen 1: the home stretch on top (every chat at once, running away from you toward the finish line at the top),
/// and one big card per chat underneath that you slide through. Tap a horse to jump to its card; swipe up on a card
/// (or tap it) for that chat's details. A horse whose chat is your turn waits at the finish with a yellow ring on its
/// number, so you can see what to tap. Cards keep the Mac's order, so nothing jumps while you look at it.
struct HomeView: View {
    @ObservedObject var relay: Relay
    let demo: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selected: String?
    @State private var detail: String?

    private var tracks: [Track] { demo ? Sample.tracks : relay.tracks }
    private var waiting: [String] { tracks.filter { $0.state == .yourTurn }.map(\.key) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if demo { DemoStrip().padding(.bottom, 14) }
                Text("DERBY")
                    .font(Fonts.sign(40))
                    .foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                Label(statusLine, systemImage: "laptopcomputer")
                    .font(Fonts.ui(13))
                    .foregroundStyle(Palette.inkMuted)
                    .padding(.bottom, 10)

                if tracks.isEmpty {
                    Text(relay.status == .live || demo ? "No chats on your Mac right now. Send a message in Claude, ChatGPT or Grok and it shows up here" : "Waiting for your Mac")
                        .font(Fonts.ui(16))
                        .foregroundStyle(Palette.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 20)
                } else {
                    HomeStretch(tracks: tracks, selected: selected, reduceMotion: reduceMotion) { key in
                        withAnimation(.easeInOut(duration: 0.35)) { selected = key }
                    }
                    .frame(height: 300)
                    .padding(.horizontal, -16)

                    cards.padding(.top, 12)

                    HStack(spacing: 8) {
                        ForEach(tracks) { t in
                            Circle()
                                .fill(t.key == current?.key ? Palette.ink : Palette.rule)
                                .frame(width: 8, height: 8)
                                .overlay { if t.state == .yourTurn { Circle().stroke(Palette.bulb, lineWidth: 2).padding(-3) } }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 12)
                    .accessibilityHidden(true)

                    Button { detail = current?.key } label: {
                        Label("Swipe up for details", systemImage: "chevron.up")
                            .font(Fonts.ui(13, .bold))
                            .foregroundStyle(Palette.inkMuted)
                            .frame(maxWidth: .infinity, minHeight: 36)
                    }
                    .buttonStyle(.plain)
                }

                if !demo {
                    Button("Unpair this phone") { relay.unpair() }
                        .font(Fonts.ui(14, .bold))
                        .foregroundStyle(Palette.inkMuted)
                        .padding(.top, 24)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(Palette.black)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { pickFirst() }
        .onChange(of: tracks.map(\.key)) { _, _ in if current == nil { pickFirst() } }
        .sensoryFeedback(.selection, trigger: selected)
        // a firm tap in the hand when a chat reaches the finish while Derby is open
        .sensoryFeedback(.success, trigger: waiting) { old, new in !Set(new).isSubset(of: Set(old)) }
        .sheet(isPresented: Binding(get: { detail != nil }, set: { if !$0 { detail = nil } })) {
            if let t = tracks.first(where: { $0.key == detail }) {
                TrackDetailView(track: t, demo: demo)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
                    .presentationBackground(Palette.black)
            } else {
                Text("This chat has ended on your Mac").font(Fonts.ui(17)).foregroundStyle(Palette.inkMuted)
                    .presentationDetents([.medium])
            }
        }
    }

    private var current: Track? { tracks.first { $0.key == selected } }

    /// Open on the first chat that's your turn, else the first chat.
    private func pickFirst() { selected = (tracks.first { $0.state == .yourTurn } ?? tracks.first)?.key }

    private var cards: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(tracks) { t in
                    ChatCard(track: t, reduceMotion: reduceMotion)
                        .padding(.horizontal, 16)
                        .containerRelativeFrame(.horizontal)
                        .id(t.key)
                        .onTapGesture { detail = t.key }
                        .simultaneousGesture(DragGesture(minimumDistance: 18).onEnded { v in
                            if v.translation.height < -40, abs(v.translation.height) > abs(v.translation.width) { detail = t.key }
                        })
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $selected)
        .scrollIndicators(.hidden)
        .padding(.horizontal, -16)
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

/// One chat, large: its number and service, its name, its state, and its lane with the horse.
struct ChatCard: View {
    let track: Track
    var reduceMotion = false
    private var yourTurn: Bool { track.state == .yourTurn }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Capsule().fill(Palette.rule).frame(width: 38, height: 5).frame(maxWidth: .infinity)
            HStack(spacing: 8) {
                LaneDot(track: track)
                Text(track.service.name).font(Fonts.ui(14)).foregroundStyle(Palette.inkMuted)
                Spacer()
                Image(systemName: track.place.symbol).font(.system(size: 14)).foregroundStyle(Palette.inkMuted)
            }
            Text(track.name)
                .font(Fonts.sign(32))
                .foregroundStyle(Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            HStack(spacing: 8) {
                if yourTurn { StateChip(state: .yourTurn) }
                Text(track.stepLine).font(Fonts.ui(15)).foregroundStyle(Palette.inkMuted).lineLimit(1)
            }
            TrackStrip(track: track, height: 34, reduceMotion: reduceMotion)
                .padding(.top, 6)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Palette.surface))
        .overlay { if yourTurn { RoundedRectangle(cornerRadius: 18).strokeBorder(Palette.bulb, lineWidth: 2.5) } }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(track.number), \(track.service.name), \(track.name): \(track.state.word). \(track.stepLine).")
        .accessibilityHint("Shows this chat's details")
        .accessibilityAddTraits(.isButton)
    }
}

/// Looking up the home stretch: the course narrows to the finish line at the top. Each chat has a lane. A horse's spot
/// says its state, as everywhere in Derby: at your feet (the gate) = idle, up the track by time = working (never
/// progress), at the finish under the lit bulb = your turn.
struct HomeStretch: View {
    let tracks: [Track]
    let selected: String?
    var reduceMotion = false
    let pick: (String) -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { tl in
            GeometryReader { geo in
                let g = StretchGeo(size: geo.size)
                ZStack(alignment: .topLeading) {
                    StretchTurf(g: g, lit: tracks.contains { $0.state == .yourTurn })
                    ForEach(Array(tracks.enumerated()), id: \.element.id) { i, t in
                        let at = g.spot(t: Self.distance(t, at: tl.date), lane: i, of: tracks.count)
                        StretchHorse(track: t, selected: t.key == selected, scale: at.scale, reduceMotion: reduceMotion) { pick(t.key) }
                            .position(x: at.x, y: at.y - 44 * at.scale)
                            .zIndex(Double(at.y))
                            .animation(reduceMotion ? nil : .easeInOut(duration: 1.2), value: at.y)
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// 0 at the gate, 1 at the finish. Working: the Mac's curve, up to 86% of the way, slowing (50 s time constant).
    static func distance(_ t: Track, at now: Date) -> CGFloat {
        switch t.state {
        case .idle, .unreadable: return 0
        case .yourTurn: return 1
        case .working:
            let s = t.since.map { max(0, now.timeIntervalSince($0)) } ?? 0
            return 0.86 * CGFloat(1 - exp(-s / 50))
        }
    }
}

/// The course in perspective: a trapezoid from the bottom of the box to the finish line near the top.
struct StretchGeo {
    let size: CGSize
    var finishY: CGFloat { 34 }
    var bottomY: CGFloat { size.height }
    var topHalf: CGFloat { size.width * 0.15 }
    var bottomHalf: CGFloat { size.width * 0.5 }
    func half(at y: CGFloat) -> CGFloat { topHalf + (bottomHalf - topHalf) * (y - finishY) / (bottomY - finishY) }

    /// Where a horse's feet are, and how big it is there.
    func spot(t: CGFloat, lane: Int, of n: Int) -> (x: CGFloat, y: CGFloat, scale: CGFloat) {
        let y = (bottomY - 10) - (bottomY - 10 - finishY - 4) * t
        let across = n <= 1 ? 0 : (CGFloat(lane) + 0.5) / CGFloat(n) - 0.5
        return (size.width / 2 + across * 2 * half(at: y) * 0.86, y, 1 - 0.5 * t)
    }
}

struct StretchTurf: View {
    let g: StretchGeo
    let lit: Bool

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, fy = g.finishY, by = g.bottomY
            func row(_ y0: CGFloat, _ y1: CGFloat) -> Path {
                var p = Path()
                p.move(to: CGPoint(x: w / 2 - g.half(at: y0), y: y0)); p.addLine(to: CGPoint(x: w / 2 + g.half(at: y0), y: y0))
                p.addLine(to: CGPoint(x: w / 2 + g.half(at: y1), y: y1)); p.addLine(to: CGPoint(x: w / 2 - g.half(at: y1), y: y1))
                p.closeSubpath(); return p
            }
            ctx.fill(row(fy, by), with: .linearGradient(Gradient(colors: [Color(hex: 0x173A18), Palette.turfStripe]),
                                                        startPoint: CGPoint(x: 0, y: fy), endPoint: CGPoint(x: 0, y: by)))
            // mowing bands, closer together toward the finish
            for i in stride(from: 0, to: 10, by: 2) {
                let y0 = fy + (by - fy) * pow(CGFloat(i) / 10, 1.6), y1 = fy + (by - fy) * pow(CGFloat(i + 1) / 10, 1.6)
                ctx.fill(row(y0, y1), with: .color(Palette.turf.opacity(0.6)))
            }
            // faint lane lines and white rails
            for k in 1..<4 {
                let f = CGFloat(k) / 4 - 0.5
                var p = Path(); p.move(to: CGPoint(x: w / 2 + f * 2 * g.half(at: fy), y: fy)); p.addLine(to: CGPoint(x: w / 2 + f * 2 * g.half(at: by), y: by))
                ctx.stroke(p, with: .color(Palette.chalk.opacity(0.16)), lineWidth: 1.2)
            }
            for side in [-1.0, 1.0] as [CGFloat] {
                var p = Path(); p.move(to: CGPoint(x: w / 2 + side * g.half(at: fy), y: fy)); p.addLine(to: CGPoint(x: w / 2 + side * g.half(at: by), y: by))
                ctx.stroke(p, with: .color(Palette.chalk.opacity(0.75)), lineWidth: 2.5)
            }
            // chalk finish line
            ctx.fill(Path(CGRect(x: w / 2 - g.topHalf, y: fy - 3, width: g.topHalf * 2, height: 4)), with: .color(Palette.chalk))
        }
        .overlay(alignment: .topLeading) {
            // the finish post with its bulb, just outside the right rail
            GeometryReader { geo in
                ZStack(alignment: .top) {
                    VStack(spacing: 0) {
                        ForEach(0..<4, id: \.self) { i in Rectangle().fill(i % 2 == 0 ? Palette.awning : Palette.chalk).frame(height: 7) }
                    }
                    .frame(width: 6)
                    .overlay(Rectangle().stroke(Color.black, lineWidth: 1))
                    .padding(.top, 10)
                    Circle()
                        .fill(lit ? Palette.bulb : Palette.paperSunk)
                        .overlay(Circle().stroke(Color.black, lineWidth: 1.2))
                        .background(Circle().fill(Palette.bulb.opacity(lit ? 0.35 : 0)).padding(-5))
                        .frame(width: 15, height: 15)
                }
                .frame(width: 15, height: 38)
                .position(x: geo.size.width / 2 + g.topHalf + 14, y: g.finishY - 17)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A horse on the stretch with its number above it. Your turn: a yellow ring on the number (tap me). The chat whose
/// card is showing: a cream ring outside that.
struct StretchHorse: View {
    let track: Track
    let selected: Bool
    let scale: CGFloat
    var reduceMotion = false
    let tap: () -> Void

    var body: some View {
        Button(action: tap) {
            VStack(spacing: 2) {
                LaneDot(track: track, size: 20)
                    .overlay { if track.state == .yourTurn { Circle().strokeBorder(Palette.bulb, lineWidth: 2.5).padding(-4) } }
                    .overlay { if selected { Circle().stroke(Palette.ink, lineWidth: 2).padding(track.state == .yourTurn ? -7 : -4) } }
                RiderView(service: track.service, working: track.state == .working,
                          phase: Double((track.number * 137) % 400) / 1000, reduceMotion: reduceMotion)
                    .frame(width: 96 * scale, height: 64 * scale)
            }
            .padding(6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(track.number), \(track.name): \(track.state.word)")
        .accessibilityHint("Shows its card")
    }
}
