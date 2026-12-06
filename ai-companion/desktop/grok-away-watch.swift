// Grok Bot away test (Dec 6). Does anything still change while Grok Bot's window is on another desktop or covered?
// Logs, once a second, only what changed:
//   - on screen: whether a Grok Bot window is on the current desktop (window list, no capture)
//   - badge: Grok Bot's Dock badge (the Dock's AXStatusLabel), needs Accessibility for whatever runs this
//   - files: names, sizes and times in Grok Bot's sand-client-persistence folder. Never contents.
// Run: swift desktop/grok-away-watch.swift 360
import AppKit
import ApplicationServices

let seconds = Int(CommandLine.arguments.dropFirst().first ?? "") ?? 300
let dir = (NSHomeDirectory() as NSString).appendingPathComponent("Library/Application Support/Grok Bot/sand-client-persistence")
let fmt = DateFormatter(); fmt.dateFormat = "HH:mm:ss"
func log(_ s: String) { print(fmt.string(from: Date()) + "  " + s); fflush(stdout) }

func onScreen() -> Bool {
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
    return list.contains { ($0[kCGWindowOwnerName as String] as? String) == "Grok Bot" && (($0[kCGWindowLayer as String] as? Int) ?? 1) == 0 }
}

func dockBadge() -> String {
    guard AXIsProcessTrusted() else { return "(no Accessibility)" }
    guard let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first else { return "(no Dock)" }
    let app = AXUIElementCreateApplication(dock.processIdentifier)
    func kids(_ e: AXUIElement) -> [AXUIElement] {
        var v: CFTypeRef?; AXUIElementCopyAttributeValue(e, kAXChildrenAttribute as CFString, &v); return v as? [AXUIElement] ?? []
    }
    func str(_ e: AXUIElement, _ a: String) -> String? {
        var v: CFTypeRef?; AXUIElementCopyAttributeValue(e, a as CFString, &v); return v as? String
    }
    for list in kids(app) { for item in kids(list) where str(item, kAXTitleAttribute) == "Grok Bot" {
        return str(item, "AXStatusLabel") ?? "none"
    } }
    return "(not in Dock)"
}

func files() -> [String: String] {
    var out: [String: String] = [:]
    for name in (try? FileManager.default.contentsOfDirectory(atPath: dir)) ?? [] {
        let a = try? FileManager.default.attributesOfItem(atPath: (dir as NSString).appendingPathComponent(name))
        let size = (a?[.size] as? NSNumber)?.intValue ?? 0
        let time = (a?[.modificationDate] as? Date).map { fmt.string(from: $0) } ?? "?"
        out[name] = "\(size) B @ \(time)"
    }
    return out
}

log("watching for \(seconds) s. Accessibility: \(AXIsProcessTrusted() ? "yes" : "no")")
var lastScreen: Bool? = nil, lastBadge = "", lastFiles = files()
log("files at start: \(lastFiles.count)")
for _ in 0..<seconds {
    let s = onScreen(); if s != lastScreen { log("on screen: \(s ? "YES" : "no (another desktop, hidden or minimized)")"); lastScreen = s }
    let b = dockBadge(); if b != lastBadge { log("badge: \(b)"); lastBadge = b }
    let f = files()
    for (name, v) in f where lastFiles[name] != v { log("file: \(name.prefix(48)) \(v)\(s ? "" : "   <- while AWAY")") }
    lastFiles = f
    Thread.sleep(forTimeInterval: 1)
}
log("done")
