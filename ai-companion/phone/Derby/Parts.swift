import SwiftUI

/// One lane of turf: gate rails at the left, chalk finish line and post at the right.
/// The horse's spot says the state: gate = idle, along the track by time = working (never progress), finish = your turn.
struct TrackStrip: View {
    let track: Track
    var height: CGFloat = 26
    var reduceMotion = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { tl in
            GeometryReader { geo in
                let w = geo.size.width
                let horseH = height * 1.55
                let horseW = horseH * 1.5
                let finishX = w - height * 1.1
                let startX = height * 0.45, arrived = finishX - horseW * 0.78
                let horseX: CGFloat = {
                    switch track.state {
                    case .idle, .unreadable: return startX
                    case .yourTurn: return arrived
                    case .working:
                        // the same curve as the Mac: up to 82% of the way, slowing down (50 s time constant)
                        let s = track.since.map { max(0, tl.date.timeIntervalSince($0)) } ?? 0
                        return startX + 0.82 * (arrived - startX) * CGFloat(1 - exp(-s / 50))
                    }
                }()
                ZStack(alignment: .topLeading) {
                    // Turf with mowing stripes.
                    Canvas { ctx, size in
                        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Palette.turf))
                        let pitch: CGFloat = 14
                        var x: CGFloat = 0
                        while x < size.width {
                            ctx.fill(Path(CGRect(x: x, y: 0, width: pitch / 2, height: size.height)), with: .color(Palette.turfStripe))
                            x += pitch
                        }
                        ctx.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: 2)), with: .color(Palette.turfLip))
                        // Gate rails.
                        for i in 0..<3 {
                            let gx = 4 + CGFloat(i) * 4
                            ctx.fill(Path(CGRect(x: gx, y: 2, width: 1.5, height: size.height - 2)), with: .color(Palette.chalk.opacity(0.35)))
                        }
                        // Chalk finish line.
                        ctx.fill(Path(CGRect(x: finishX, y: 2, width: 2, height: size.height - 2)), with: .color(Palette.chalk.opacity(0.85)))
                    }
                    .frame(height: height)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .offset(y: horseH - height)

                    // Finish post: red-and-white with an ink edge, standing on the chalk line; the bulb sits on top.
                    // Unlit = paper-sunk, lit = bulb with a flat ring (design/components/derby.css .track__bulb).
                    let lit = track.state == .yourTurn
                    ZStack(alignment: .top) {
                        VStack(spacing: 0) {
                            ForEach(0..<4, id: \.self) { i in
                                Rectangle().fill(i % 2 == 0 ? Palette.awning : Palette.chalk).frame(height: (horseH - 7) / 4)
                            }
                        }
                        .frame(width: 5)
                        .overlay(Rectangle().stroke(Color.black, lineWidth: 1))
                        .padding(.top, 7)
                        Circle()
                            .fill(lit ? Palette.bulb : Palette.paperSunk)
                            .overlay(Circle().stroke(Color.black, lineWidth: 1.2))
                            .background(Circle().fill(Palette.bulb.opacity(lit ? 0.35 : 0)).padding(-3))
                            .frame(width: 10, height: 10)
                    }
                    .frame(width: 10, height: horseH)
                    .offset(x: finishX - 2, y: 0)

                    if track.state != .unreadable {
                        RiderView(service: track.service, working: track.state == .working,
                                  phase: Double((track.number * 137) % 400) / 1000, reduceMotion: reduceMotion)
                            .frame(width: horseW, height: horseH)
                            .offset(x: horseX, y: horseH * 0.12)
                            .animation(reduceMotion ? nil : .linear(duration: 1), value: horseX)
                    }
                }
            }
        }
        .frame(height: height * 1.55 + 2)
        .accessibilityHidden(true)
    }
}

/// The horse and rider sprites, as on the Mac (design/riders/, copied by sync-design.sh). Each PNG is a 450 × 300
/// canvas drawn whole in the horse's 3:2 frame, so a pose swap never moves the horse. Working (gallop option D): the
/// four gallop frames show 100 ms each, the rider lifts once a stride (up 6 at 35%, up 4 at 60%, in the sprite's
/// 120 × 80 units), and speed streaks run behind, each lane offset so they don't move in step. One image per tick,
/// never cross-faded. Your turn and idle: standing. Reduce Motion: gallop frame 1, no lift.
struct RiderView: View {
    let service: Service
    let working: Bool
    var phase: Double = 0
    var reduceMotion = false

    var body: some View {
        GeometryReader { g in
            let k = g.size.width / 120
            if working && !reduceMotion {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { tl in
                    let t = tl.date.timeIntervalSinceReferenceDate + phase
                    content(k, pose: "gallop-\(Int(t / 0.1) % 4 + 1)", lift: Self.lift((t / 0.4).truncatingRemainder(dividingBy: 1)),
                            dash: CGFloat((t / 0.6).truncatingRemainder(dividingBy: 1)) * 26)
                }
            } else {
                content(k, pose: working ? "gallop-1" : "your-turn", lift: 0, dash: 0)
            }
        }
        .accessibilityHidden(true)
    }

    private func content(_ k: CGFloat, pose: String, lift: CGFloat, dash: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            if working {
                // the web's streaks: M-6 30h-34 M-2 44h-46 M-8 56h-28, white 55%, dashed 18 8
                Canvas { ctx, _ in
                    var p = Path()
                    for (x, y, len) in [(-6.0, 30.0, 34.0), (-2, 44, 46), (-8, 56, 28)] as [(CGFloat, CGFloat, CGFloat)] {
                        p.move(to: CGPoint(x: (x + 60) * k, y: y * k)); p.addLine(to: CGPoint(x: (x - len + 60) * k, y: y * k))
                    }
                    ctx.stroke(p, with: .color(.white.opacity(0.55)),
                               style: StrokeStyle(lineWidth: 3 * k, lineCap: .round, dash: [18 * k, 8 * k], dashPhase: dash * k))
                }
                .frame(width: 180 * k, height: 80 * k)
                .offset(x: -60 * k)
            }
            Group {
                if let img = Self.image("\(service.rider)-\(pose)") { Image(uiImage: img).resizable().interpolation(.high) }
                else { HorseView(silk: Palette.silk(service), galloping: working) }   // frames missing: the drawn horse
            }
            .frame(width: 120 * k, height: 80 * k)
            .offset(y: -lift * k)
            .transaction { $0.animation = nil }
        }
    }

    static func lift(_ f: Double) -> CGFloat {
        let pts: [(Double, Double)] = [(0, 0), (0.35, 6), (0.6, 4), (1, 0)]
        for i in 1..<pts.count where f <= pts[i].0 {
            let a = pts[i - 1], b = pts[i]
            return CGFloat(a.1 + (b.1 - a.1) * (f - a.0) / (b.0 - a.0))
        }
        return 0
    }

    private static var cache: [String: UIImage] = [:]
    static func image(_ name: String) -> UIImage? {
        if let i = cache[name] { return i }
        let url = Bundle.main.url(forResource: name, withExtension: "png")
            ?? Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "Riders")
        guard let url, let i = UIImage(contentsOfFile: url.path) else { return nil }
        cache[name] = i
        return i
    }
}

/// The lane number on a silk dot, like the placard on the lawn.
struct LaneDot: View {
    let track: Track
    var size: CGFloat = 22
    var body: some View {
        Text("\(track.number)")
            .font(Fonts.sign(size * 0.72))
            .foregroundStyle(Palette.onSilk(track.service))
            .frame(width: size, height: size)
            .background(Circle().fill(Palette.silk(track.service)))
            .accessibilityHidden(true)
    }
}

/// The chip that names a state. Only "Your turn" gets the yellow fill.
struct StateChip: View {
    let state: TrackState
    var body: some View {
        HStack(spacing: 4) {
            switch state {
            case .yourTurn: Image(systemName: "bell.fill").font(.system(size: 10, weight: .bold))
            case .working: Text("»").font(Fonts.ui(13, .bold))
            case .idle, .unreadable: EmptyView()
            }
            Text(state.word).font(Fonts.ui(13, .bold))
        }
        .padding(.horizontal, 9)
        .frame(height: 24)
        .foregroundStyle(state == .yourTurn ? Palette.onBulb : Palette.ink)
        .background {
            switch state {
            case .yourTurn: Capsule().fill(Palette.bulb)
            case .working: Capsule().strokeBorder(Palette.ink, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2.5]))
            case .idle, .unreadable: Capsule().fill(Palette.surfaceRaised)
            }
        }
    }
}

/// Every screen of this mockup sits under this strip (Derby's DemoBanner rule).
struct DemoStrip: View {
    var body: some View {
        HStack(spacing: 8) {
            Text("MADE-UP DATA")
                .font(Fonts.mono(11))
                .tracking(0.4)
                .padding(.horizontal, 5)
                .frame(height: 18)
                .background(RoundedRectangle(cornerRadius: 4).fill(Palette.ink))
                .foregroundStyle(Color.black)
            Text("Sample session: a gig poster")
                .font(Fonts.ui(13))
                .foregroundStyle(Palette.inkMuted)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}
