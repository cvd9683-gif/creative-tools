import SwiftUI

/// One lane of turf: gate rails at the left, chalk finish line and post at the right.
/// The horse's spot says the state: gate = idle, mid-track = working, finish = your turn.
struct TrackStrip: View {
    let track: Track
    var height: CGFloat = 26

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let horseH = height * 1.55
            let horseW = horseH * 1.5
            let finishX = w - height * 1.1
            let horseX: CGFloat = {
                switch track.state {
                case .idle: return height * 0.45
                case .working: return w * 0.42
                case .yourTurn: return finishX - horseW * 0.78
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

                // Finish post: red-and-white, with the bulb on top.
                VStack(spacing: 2) {
                    Circle()
                        .fill(track.state == .yourTurn ? Palette.bulb : Palette.rule)
                        .overlay(Circle().stroke(Color.black, lineWidth: 1))
                        .shadow(color: track.state == .yourTurn ? Palette.bulb.opacity(0.8) : .clear, radius: 5)
                        .frame(width: 9, height: 9)
                    VStack(spacing: 0) {
                        ForEach(0..<4, id: \.self) { i in
                            Rectangle().fill(i % 2 == 0 ? Palette.awning : Palette.chalk).frame(width: 3, height: (horseH - 11) / 4)
                        }
                    }
                }
                .offset(x: finishX + 5, y: 0)

                HorseView(silk: Palette.silk(track.service), galloping: track.state == .working)
                    .frame(width: horseW, height: horseH)
                    .offset(x: horseX, y: horseH * 0.12)
            }
        }
        .frame(height: height * 1.55 + 2)
        .accessibilityHidden(true)
    }
}

/// The lane number on a silk dot, like the placard on the lawn.
struct LaneDot: View {
    let track: Track
    var size: CGFloat = 22
    var body: some View {
        Text("\(track.id)")
            .font(Fonts.sign(size * 0.72))
            .foregroundStyle(Palette.onBulb)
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
            case .idle: EmptyView()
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
            case .idle: Capsule().fill(Palette.surfaceRaised)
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
