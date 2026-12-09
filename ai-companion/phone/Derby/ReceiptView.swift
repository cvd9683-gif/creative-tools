import SwiftUI

/// Screen 3: a receipt, read-only. A paper slip on black: one bar, one sentence, one prompt to try.
struct ReceiptView: View {
    let receipt: Receipt

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                DemoStrip().padding(.bottom, 18)
                slip
                Text("Make a handoff from this chat on your Mac.")
                    .font(Fonts.ui(13))
                    .foregroundStyle(Palette.inkMuted)
                    .padding(.top, 18)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(Palette.black)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Palette.black, for: .navigationBar)
    }

    private var slip: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Head
            Text("RECEIPT")
                .font(Fonts.sign(30))
                .foregroundStyle(Palette.Paper.ink)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 8) {
                Text(receipt.service.name)
                    .font(Fonts.ui(12, .bold))
                    .padding(.horizontal, 7).frame(height: 20)
                    .background(Capsule().fill(Palette.Paper.silkClaude))
                    .foregroundStyle(Palette.Paper.ground)
                Text(receipt.name).font(Fonts.ui(17, .bold)).foregroundStyle(Palette.Paper.ink)
            }
            .padding(.top, 8)
            Text(receipt.when)
                .font(Fonts.ui(13))
                .foregroundStyle(Palette.Paper.inkMuted)
                .padding(.top, 4)

            perforation.padding(.vertical, 16)

            // Tokens: one bar, your words vs Claude's words.
            figureLine("Your \(receipt.yourPrompts) prompts", k: receipt.yourK)
            figureLine("Claude's \(receipt.yourPrompts) replies", k: receipt.repliesK).padding(.top, 6)
            TokenBar(yours: receipt.yourK, replies: receipt.repliesK)
                .frame(height: 16)
                .padding(.top, 12)
                .accessibilityElement()
                .accessibilityLabel("Bar: your prompts about \(fmt(receipt.yourK)) thousand tokens, Claude's replies about \(fmt(receipt.repliesK)) thousand")
            Text(receipt.sentence)
                .font(Fonts.ui(15))
                .foregroundStyle(Palette.Paper.ink)
                .padding(.top, 12)

            perforation.padding(.vertical, 16)

            // Try next time: one prompt swap.
            Text("Try next time")
                .font(Fonts.ui(13, .bold))
                .foregroundStyle(Palette.Paper.inkMuted)
                .padding(.bottom, 8)
            Text("You wrote " + receipt.cites.map { "#\($0)" }.joined(separator: ", "))
                .font(Fonts.ui(13, .bold))
                .foregroundStyle(Palette.Paper.ink)
            VStack(alignment: .leading, spacing: 4) {
                ForEach(receipt.quotes, id: \.self) { q in
                    Text("\u{201C}\(q)\u{201D}").font(Fonts.ui(14)).foregroundStyle(Palette.Paper.ink)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 4).fill(Palette.Paper.sunk))
            .padding(.top, 6)

            Image(systemName: "arrow.down")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Palette.Paper.inkMuted)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .accessibilityHidden(true)

            Text("Could be")
                .font(Fonts.ui(13, .bold))
                .foregroundStyle(Palette.Paper.ink)
            Text(receipt.couldBe)
                .font(Fonts.ui(14))
                .foregroundStyle(Palette.Paper.ink)
                .padding(10)
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Palette.Paper.ink, lineWidth: 1.5))
                .padding(.top, 6)
            HStack(spacing: 6) {
                Text("≈ \(fmt(receipt.savingK))k fewer tokens").font(Fonts.mono(13)).foregroundStyle(Palette.Paper.ink)
                EstimateTag()
            }
            .padding(.top, 10)
            Text(receipt.why)
                .font(Fonts.hand(15))
                .foregroundStyle(Palette.Paper.inkMuted)
                .padding(.top, 8)

            Text("≈ is a guess from text length (about 4 characters a token).")
                .font(Fonts.ui(12))
                .foregroundStyle(Palette.Paper.inkMuted)
                .padding(.top, 18)
        }
        .padding(18)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.Paper.ground)
        .clipShape(TornEdge())
        .accessibilityElement(children: .contain)
    }

    private func figureLine(_ label: String, k: Double) -> some View {
        HStack(spacing: 6) {
            Text(label).font(Fonts.ui(15)).foregroundStyle(Palette.Paper.ink)
            Spacer()
            Text("≈ \(fmt(k))k").font(Fonts.mono(14)).foregroundStyle(Palette.Paper.ink)
            EstimateTag()
        }
    }

    private var perforation: some View {
        Line().stroke(Palette.Paper.rule, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])).frame(height: 1.5)
    }

    private func fmt(_ v: Double) -> String { String(format: "%.1f", v) }
}

/// Your part solid ink, Claude's part hatched.
struct TokenBar: View {
    let yours: Double, replies: Double
    var body: some View {
        GeometryReader { g in
            let total = yours + replies
            let yw = max(6, g.size.width * yours / total)
            ZStack(alignment: .leading) {
                Canvas { ctx, size in
                    var x: CGFloat = -size.height
                    while x < size.width {
                        var p = Path()
                        p.move(to: CGPoint(x: x, y: size.height)); p.addLine(to: CGPoint(x: x + size.height, y: 0))
                        ctx.stroke(p, with: .color(Palette.Paper.ink), lineWidth: 1.2)
                        x += 5
                    }
                }
                Rectangle().fill(Palette.Paper.ink).frame(width: yw)
            }
            .overlay(Rectangle().strokeBorder(Palette.Paper.ink, lineWidth: 1.5))
        }
    }
}

struct EstimateTag: View {
    var body: some View {
        Text("≈ ESTIMATE")
            .font(Fonts.mono(10))
            .tracking(0.4)
            .foregroundStyle(Palette.Paper.estimate)
            .padding(.horizontal, 4)
            .frame(height: 17)
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Palette.Paper.estimate, style: StrokeStyle(lineWidth: 1, dash: [2.5, 2])))
            .accessibilityLabel("estimate")
    }
}

struct Line: Shape {
    func path(in r: CGRect) -> Path { var p = Path(); p.move(to: CGPoint(x: 0, y: r.midY)); p.addLine(to: CGPoint(x: r.width, y: r.midY)); return p }
}

/// Paper slip with a zigzag bottom edge, as if torn off the printer.
struct TornEdge: Shape {
    func path(in r: CGRect) -> Path {
        let tooth: CGFloat = 10, depth: CGFloat = 6
        var p = Path()
        p.move(to: .zero)
        p.addLine(to: CGPoint(x: r.width, y: 0))
        p.addLine(to: CGPoint(x: r.width, y: r.height - depth))
        var x = r.width
        var down = true
        while x > 0 {
            x = max(0, x - tooth / 2)
            p.addLine(to: CGPoint(x: x, y: down ? r.height : r.height - depth))
            down.toggle()
        }
        p.addLine(to: CGPoint(x: 0, y: 0))
        p.closeSubpath()
        return p
    }
}
