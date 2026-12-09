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
    /// Out of sight (the dropdown is closed): hold one frame instead of redrawing 20 times a second (CPU, Dec 6)
    var paused = false
    /// Redraws a second. The small pill horse uses 10: a pose lasts 0.1 s, so every pose still shows (CPU, Dec 6)
    var fps: Double = 20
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
            if working && !reduceMotion && !paused {
                // 20 a second is enough: a pose lasts 0.1 s, so each one still shows (was 30, Dec 6: CPU)
                TimelineView(.animation(minimumInterval: 1.0 / fps)) { tl in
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
                // the sprite pre-shrunk to the size it's drawn at, once, so a frame is a plain copy, not a resample
                // of the full 450 × 300 canvas (CPU, Dec 6)
                if let img = Self.image(service, name, size: CGSize(width: 120 * k, height: 80 * k)) {
                    Image(nsImage: img).resizable().interpolation(.medium)
                } else {
                    HorseView(silk: Carn.silk(service))   // sprites missing (bare swift build)
                }
            }
            .frame(width: 120 * k, height: 80 * k)
            .offset(y: -lift * k)          // the rider lifts; the streaks stay put
            .transaction { $0.animation = nil }   // a frame swap is instant: never cross-faded
        }
    }

    private static var scaled: [String: NSImage] = [:]
    /// The sprite at `size` points (drawn at 2× for Retina), made once per size and kept.
    static func image(_ service: String, _ pose: String, size: CGSize) -> NSImage? {
        let pw = Int((size.width * 2).rounded()), ph = Int((size.height * 2).rounded())
        guard pw > 0, ph > 0, let src = image(service, pose) else { return image(service, pose) }
        let key = "\(service)-\(pose)@\(pw)x\(ph)"
        if let i = scaled[key] { return i }
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pw, pixelsHigh: ph, bitsPerSample: 8, samplesPerPixel: 4,
                                         hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
              let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return src }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = ctx
        ctx.imageInterpolation = .high
        src.draw(in: NSRect(x: 0, y: 0, width: pw, height: ph), from: .zero, operation: .copy, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()
        rep.size = size
        let img = NSImage(size: size)
        img.addRepresentation(rep)
        if scaled.count > 200 { scaled.removeAll() }   // sizes change only when the window does
        scaled[key] = img
        return img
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
