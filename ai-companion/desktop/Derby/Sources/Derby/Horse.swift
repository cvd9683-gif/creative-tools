import SwiftUI

/// Minimal SVG path reader for the horse: M L H V C Z, absolute and relative.
enum SVGPath {
    static func parse(_ d: String) -> Path {
        var path = Path()
        var tokens: [String] = []
        var num = ""
        func flush() { if !num.isEmpty { tokens.append(num); num = "" } }
        for ch in d {
            if "MmLlHhVvCcZz".contains(ch) { flush(); tokens.append(String(ch)) }
            else if ch == "-" { flush(); num = "-" }
            else if ch == "." && num.contains(".") { flush(); num = "." }
            else if ch.isNumber || ch == "." { num.append(ch) }
            else { flush() }
        }
        flush()
        var i = 0, cmd: Character = "M"
        var cur = CGPoint.zero, start = CGPoint.zero
        func n() -> CGFloat { defer { i += 1 }; return CGFloat(Double(tokens[i]) ?? 0) }
        while i < tokens.count {
            if let c = tokens[i].first, tokens[i].count == 1, "MmLlHhVvCcZz".contains(c) { cmd = c; i += 1; if c == "Z" || c == "z" { path.closeSubpath(); cur = start; continue } }
            let rel = cmd.isLowercase
            let o = rel ? cur : .zero
            switch cmd.uppercased() {
            case "M": cur = CGPoint(x: o.x + n(), y: o.y + n()); start = cur; path.move(to: cur); cmd = rel ? "l" : "L"
            case "L": cur = CGPoint(x: o.x + n(), y: o.y + n()); path.addLine(to: cur)
            case "H": cur.x = (rel ? cur.x : 0) + n(); path.addLine(to: cur)
            case "V": cur.y = (rel ? cur.y : 0) + n(); path.addLine(to: cur)
            case "C":
                let c1 = CGPoint(x: o.x + n(), y: o.y + n()), c2 = CGPoint(x: o.x + n(), y: o.y + n())
                cur = CGPoint(x: o.x + n(), y: o.y + n()); path.addCurve(to: cur, control1: c1, control2: c2)
            default: i += 1
            }
        }
        return path
    }
}

/// The Derby horse (design/components/derby.js), drawn natively. 120×80 design units, scaled to fit.
/// Gallops through four poses while its chat is working; stands still otherwise or with Reduce Motion on.
struct HorseView: View {
    let silk: Color
    var galloping = false
    var reduceMotion = false

    private static let ink = Color(hex: 0x1B1A17), coat = Color(hex: 0xA8612F), coatFar = Color(hex: 0x7D4521), white = Color(hex: 0xFFFDF8)
    private static let cache: [String: Path] = {
        var c: [String: Path] = [:]
        func add(_ d: String) { if c[d] == nil { c[d] = SVGPath.parse(d) } }
        for p in HorseGeo.poses.values {
            add(p.tail)
            for l in p.far + p.near { add(l.upper); add(l.lower); add(l.hoof) }
        }
        [HorseGeo.body, HorseGeo.mane, HorseGeo.cloth, HorseGeo.torso, HorseGeo.jleg, HorseGeo.arm, HorseGeo.reins].forEach(add)
        return c
    }()

    var body: some View {
        if galloping && !reduceMotion {
            TimelineView(.animation(minimumInterval: 0.11)) { tl in
                let frame = Int(tl.date.timeIntervalSinceReferenceDate / 0.11) % 4
                canvas("gallop-\(frame + 1)")
            }
        } else {
            canvas("still")
        }
    }

    private func canvas(_ pose: String) -> some View {
        Canvas { ctx, size in
            guard let g = HorseGeo.poses[pose] else { return }
            let k = min(size.width / 120, size.height / 80)
            ctx.translateBy(x: (size.width - 120 * k) / 2, y: (size.height - 80 * k) / 2)
            ctx.scaleBy(x: k, y: k)
            ctx.translateBy(x: 0, y: g.bob)
            ctx.translateBy(x: 60, y: 44); ctx.rotate(by: .degrees(g.tilt)); ctx.translateBy(x: -60, y: -44)
            let P = Self.cache
            func stroke(_ d: String, _ c: Color, _ w: CGFloat) { ctx.stroke(P[d]!, with: .color(c), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round)) }
            func shape(_ d: String, fill: Color, line: CGFloat) { ctx.fill(P[d]!, with: .color(fill)); stroke(d, Self.ink, line) }
            func legs(_ list: [HorseGeo.Leg], _ coat: Color) {
                for l in list {
                    stroke(l.upper, Self.ink, 11); stroke(l.lower, Self.ink, 6.6)
                    stroke(l.upper, coat, 7.6); stroke(l.lower, coat, 3.4)
                    stroke(l.hoof, Self.ink, 6.2)
                }
            }
            ctx.fill(P[g.tail]!, with: .color(Self.ink))
            legs(g.far, Self.coatFar)
            shape(HorseGeo.body, fill: Self.coat, line: 1.8)
            stroke(HorseGeo.mane, Self.ink, 1.8)
            ctx.fill(Path(ellipseIn: CGRect(x: 99.2, y: 15.2, width: 2.6, height: 2.6)), with: .color(Self.ink))
            legs(g.near, Self.coat)
            shape(HorseGeo.cloth, fill: silk, line: 1.6)
            stroke(HorseGeo.jleg, Self.ink, 5.6); stroke(HorseGeo.jleg, Self.white, 3)
            shape(HorseGeo.torso, fill: silk, line: 1.6)
            stroke(HorseGeo.arm, Self.ink, 2.4); stroke(HorseGeo.reins, Self.ink, 0.9)
            let cap = Path(ellipseIn: CGRect(x: 74.1, y: 7.1, width: 8.8, height: 8.8))
            ctx.fill(cap, with: .color(silk)); ctx.stroke(cap, with: .color(Self.ink), lineWidth: 1.6)
            var peak = Path(); peak.move(to: CGPoint(x: 81.5, y: 9.5)); peak.addLine(to: CGPoint(x: 85.5, y: 11))
            ctx.stroke(peak, with: .color(Self.ink), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
        }
        .accessibilityHidden(true)
    }
}

/// The yellow finish bulb. Lit = someone's turn.
struct BulbView: View {
    var lit = true
    var body: some View {
        Circle()
            .fill(lit ? Palette.bulb : Palette.track)
            .shadow(color: lit ? Palette.bulb.opacity(0.85) : .clear, radius: 5)
            .accessibilityHidden(true)
    }
}
