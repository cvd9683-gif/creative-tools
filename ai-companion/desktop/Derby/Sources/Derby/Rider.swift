import AppKit
import SwiftUI

/// The horse and rider sprites for the lanes (design/riders/, by the design agent; the web side is ab0887c).
/// Each PNG is a 450 × 300 canvas with a shared hoof line, drawn whole in the old horse's 3:2 frame, so switching
/// poses never moves the horse. Still images: galloping while working, standing when it's your turn or idle.
///
/// Until real gallop frames exist, a working rider moves like the web's (`@keyframes stride`, design/components/
/// derby.css): it rocks nose-up then nose-down around a point near the hooves and bounces, once every 0.52 s, each
/// lane offset so they don't move in step. Speed streaks run behind it. Reduce Motion: still, streaks still drawn.
struct RiderView: View {
    let service: String
    let working: Bool
    var phase: Double = 0          // seconds, so lanes don't stride in step
    var reduceMotion = false

    static let cycle = 0.52
    /// (time 0…1, x, y, degrees) in the horse's 120 × 80 units, as in the CSS keyframes
    static let stride: [(Double, CGFloat, CGFloat, Double)] = [
        (0, 0, 0, 0), (0.20, 1.2, -3.2, -3), (0.45, 1.8, -4, -0.5), (0.70, 0.6, -0.8, 2.4), (0.85, 0, 0.4, 1), (1, 0, 0, 0)]

    var body: some View {
        GeometryReader { g in
            let k = g.size.width / 120
            if working && !reduceMotion {
                TimelineView(.animation) { tl in
                    let t = tl.date.timeIntervalSinceReferenceDate + phase
                    frame(k, Self.pose((t / Self.cycle).truncatingRemainder(dividingBy: 1)), dash: CGFloat((t / 0.6).truncatingRemainder(dividingBy: 1)) * 26)
                }
            } else {
                frame(k, (0, 0, 0), dash: 0)
            }
        }
        .accessibilityHidden(true)
    }

    private func frame(_ k: CGFloat, _ p: (CGFloat, CGFloat, Double), dash: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            if working {
                // the web's streaks: M-6 30h-34 M-2 44h-46 M-8 56h-28, white 55%, 3 wide, dashed 18 8, moving
                Canvas { ctx, _ in
                    var s = Path()
                    for (x, y, len) in [(-6.0, 30.0, 34.0), (-2, 44, 46), (-8, 56, 28)] as [(CGFloat, CGFloat, CGFloat)] {
                        s.move(to: CGPoint(x: (x + 60) * k, y: y * k)); s.addLine(to: CGPoint(x: (x - len + 60) * k, y: y * k))
                    }
                    ctx.stroke(s, with: .color(.white.opacity(0.5)),
                               style: StrokeStyle(lineWidth: 3 * k, lineCap: .round, dash: [18 * k, 8 * k], dashPhase: dash * k))
                }
                .frame(width: 180 * k, height: 80 * k)
                .offset(x: -60 * k)
            }
            rider
                .rotationEffect(.degrees(p.2), anchor: UnitPoint(x: 0.46, y: 0.92))
                .offset(x: p.0 * k, y: p.1 * k)
        }
    }

    @ViewBuilder private var rider: some View {
        if let img = Self.image(service, working) {
            Image(nsImage: img).resizable().interpolation(.high)
        } else {
            HorseView(silk: Carn.silk(service))   // sprites missing (a bare swift build): the drawn horse, still
        }
    }

    /// The stride at time t (0…1), linear between keyframes like the CSS animation.
    static func pose(_ t: Double) -> (CGFloat, CGFloat, Double) {
        for i in 1..<stride.count where t <= stride[i].0 {
            let a = stride[i - 1], b = stride[i], f = (t - a.0) / (b.0 - a.0)
            return (a.1 + (b.1 - a.1) * CGFloat(f), a.2 + (b.2 - a.2) * CGFloat(f), a.3 + (b.3 - a.3) * f)
        }
        return (0, 0, 0)
    }

    private static var cache: [String: NSImage] = [:]
    static func image(_ service: String, _ working: Bool) -> NSImage? {
        let svc = ["claude", "chatgpt", "grok", "gemini"].contains(service) ? service : "other"
        let name = "\(svc)-\(working ? "working" : "your-turn")"
        if let i = cache[name] { return i }
        // packed into the app by build.sh; from the repo for a debug build
        let dirs = [Bundle.main.resourceURL?.appendingPathComponent("riders"),
                    (Bundle.main.object(forInfoDictionaryKey: "DerbyRoot") as? String).map { URL(fileURLWithPath: $0).appendingPathComponent("design/riders") },
                    ProcessInfo.processInfo.environment["DERBY_ROOT"].map { URL(fileURLWithPath: $0).appendingPathComponent("design/riders") }]
        for d in dirs.compactMap({ $0 }) {
            if let i = NSImage(contentsOf: d.appendingPathComponent(name + ".png")) { cache[name] = i; return i }
        }
        return nil
    }
}
