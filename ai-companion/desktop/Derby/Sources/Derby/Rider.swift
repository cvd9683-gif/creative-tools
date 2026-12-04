import AppKit
import SwiftUI

/// The horse and rider sprites for the lanes (design/riders/, by the design agent; the web side is ab0887c).
/// Each PNG is a 450 × 300 canvas with a shared hoof line, drawn whole in the old horse's 3:2 frame, so switching
/// poses never moves the horse. Standing (your-turn.png) when it's your turn or idle.
///
/// While working, the four gallop frames (<service>-gallop-1…4.png) cycle every 130 ms (0.52 s a stride), each lane
/// offset so they don't move in step, with the web's speed streaks behind. Reduce Motion: frame 1, still streaks.
struct RiderView: View {
    let service: String
    let working: Bool
    var phase: Double = 0          // seconds, so lanes don't gallop in step
    var reduceMotion = false
    static let frameTime = 0.13

    var body: some View {
        GeometryReader { g in
            let k = g.size.width / 120
            if working && !reduceMotion {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { tl in
                    let t = tl.date.timeIntervalSinceReferenceDate + phase
                    let frame = Int(t / Self.frameTime) % 4 + 1
                    content(k, name: "gallop-\(frame)", dash: CGFloat((t / 0.6).truncatingRemainder(dividingBy: 1)) * 26)
                }
            } else {
                content(k, name: working ? "gallop-1" : "your-turn", dash: 0)
            }
        }
        .accessibilityHidden(true)
    }

    private func content(_ k: CGFloat, name: String, dash: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            if working {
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
            if let img = Self.image(service, name) {
                Image(nsImage: img).resizable().interpolation(.high).frame(width: 120 * k, height: 80 * k)
            } else {
                HorseView(silk: Carn.silk(service)).frame(width: 120 * k, height: 80 * k)   // sprites missing (bare swift build)
            }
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
