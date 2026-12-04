import AppKit
import SwiftUI

/// The horse and rider sprites for the lanes (design/riders/, by the design agent; the web side is ab0887c).
/// Each PNG is a 450 × 300 canvas with a shared hoof line, drawn whole in the old horse's 3:2 frame, so switching
/// poses never moves the horse. Standing (your-turn.png) when it's your turn or idle.
///
/// While working (gallop option D, Cathy Dec 4; web 4471f2f): the four gallop frames (<service>-gallop-1…4.png) show
/// 100 ms each (0.4 s a stride) and the whole rider lifts once a stride, each lane offset so they don't move in step,
/// with the web's speed streaks behind. One image per tick, no fade between frames. Reduce Motion: frame 1, no lift.
struct RiderView: View {
    let service: String
    let working: Bool
    var phase: Double = 0          // seconds, so lanes don't gallop in step
    var reduceMotion = false
    /// the speed streaks behind the horse (lanes); the pill keeps its own rim streaks instead
    var streaks = true
    static let frameTime = 0.1, stride = 0.4
    /// lift through the stride, in the sprite's 120 × 80 units (web `@keyframes lbob`): up 6 at 35%, up 4 at 60%
    static func lift(_ f: Double) -> CGFloat {
        let pts: [(Double, Double)] = [(0, 0), (0.35, 6), (0.6, 4), (1, 0)]
        for i in 1..<pts.count where f <= pts[i].0 {
            let a = pts[i - 1], b = pts[i]
            return CGFloat(a.1 + (b.1 - a.1) * (f - a.0) / (b.0 - a.0))
        }
        return 0
    }

    var body: some View {
        GeometryReader { g in
            let k = g.size.width / 120
            if working && !reduceMotion {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { tl in
                    let t = tl.date.timeIntervalSinceReferenceDate + phase
                    let frame = Int(t / Self.frameTime) % 4 + 1
                    let f = (t / Self.stride).truncatingRemainder(dividingBy: 1)
                    content(k, name: "gallop-\(frame)", lift: Self.lift(f), dash: CGFloat((t / 0.6).truncatingRemainder(dividingBy: 1)) * 26)
                }
            } else {
                content(k, name: working ? "gallop-1" : "your-turn", lift: 0, dash: 0)
            }
        }
        .accessibilityHidden(true)
    }

    private func content(_ k: CGFloat, name: String, lift: CGFloat, dash: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            if working && streaks {
                // the web's streaks (derby.js): M-6 30h-34 M-2 44h-46 M-8 56h-28 in the horse's 120 × 80 units,
                // white 55%, 3 wide, round caps, dashed 18 8, moving 26 units every 0.6 s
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
                if let img = Self.image(service, name) {
                    Image(nsImage: img).resizable().interpolation(.high)
                } else {
                    HorseView(silk: Carn.silk(service))   // sprites missing (bare swift build)
                }
            }
            .frame(width: 120 * k, height: 80 * k)
            .offset(y: -lift * k)          // the rider lifts; the streaks stay put
            .transaction { $0.animation = nil }   // a frame swap is instant: never cross-faded
        }
    }

    private static var cache: [String: NSImage] = [:]
    static func image(_ service: String, _ pose: String) -> NSImage? {
        let svc = ["claude", "chatgpt", "grok", "gemini"].contains(service) ? service : "other"
        let name = "\(svc)-\(pose)"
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
