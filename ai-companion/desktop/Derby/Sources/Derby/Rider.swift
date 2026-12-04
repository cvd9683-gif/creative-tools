import AppKit
import SwiftUI

/// The horse and rider sprites for the lanes (design/riders/, by the design agent; the web side is ab0887c).
/// Each PNG is a 450 × 300 canvas with a shared hoof line, drawn whole in the old horse's 3:2 frame, so switching
/// poses never moves the horse. Still images: galloping while working, standing when it's your turn or idle.
struct RiderView: View {
    let service: String
    let working: Bool

    var body: some View {
        if let img = Self.image(service, working) {
            Image(nsImage: img).resizable().interpolation(.high).accessibilityHidden(true)
        } else {
            HorseView(silk: Carn.silk(service))   // sprites missing (a bare swift build): the drawn horse, still
        }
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
