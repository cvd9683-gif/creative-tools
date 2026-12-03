// Derby desktop test (a): does an Accessibility observer keep working after its window leaves the current desktop?
//
//     swift ai-companion/desktop/ax-watch.swift [seconds] [app name]     (defaults: 600, Claude)
//
// Have the app's chat window on the CURRENT desktop when you start it. It grabs that window once, adds an
// AXObserver, then logs one line per second:
//   notes      notifications received that second (value changed, created, destroyed, …)
//   listed     is the window still in the app's window list (that list only covers the current desktop)
//   handle     does the window grabbed at the start still answer (role read OK)
//   stop       is a Stop button visible inside that window, read through the grabbed handle
//   nodes      elements walked through the grabbed handle
// plus a line whenever you switch desktops or full-screen Spaces.
//
// It only reads. No chat text is logged, only counts and short button labels.

import AppKit
import ApplicationServices
import Foundation

setvbuf(stdout, nil, _IOLBF, 0)
// Desktop-switch notifications only arrive in a process that has an NSApplication.
let nsApp = NSApplication.shared
nsApp.setActivationPolicy(.prohibited)
let args = CommandLine.arguments
let seconds = args.count > 1 ? Double(args[1]) ?? 600 : 600
let appName = args.count > 2 ? args[2] : "Claude"

func attr(_ el: AXUIElement, _ name: String) -> AnyObject? {
    var v: AnyObject?
    return AXUIElementCopyAttributeValue(el, name as CFString, &v) == .success ? v : nil
}
func str(_ el: AXUIElement, _ name: String) -> String? { (attr(el, name) as? String).flatMap { $0.isEmpty ? nil : $0 } }
let clock = DateFormatter(); clock.dateFormat = "HH:mm:ss"
func log(_ s: String) { print("\(clock.string(from: Date()))  \(s)") }

guard AXIsProcessTrusted() else { print("No Accessibility permission for this terminal."); exit(1) }
guard let app = NSWorkspace.shared.runningApplications.first(where: { $0.localizedName == appName && $0.activationPolicy == .regular }) else {
    print("\(appName) isn't running."); exit(1)
}
let pid = app.processIdentifier
let root = AXUIElementCreateApplication(pid)
AXUIElementSetAttributeValue(root, "AXManualAccessibility" as CFString, kCFBooleanTrue)
Thread.sleep(forTimeInterval: 3)

func windows() -> [AXUIElement] { (attr(root, kAXWindowsAttribute) as? [AXUIElement]) ?? [] }
// The chat window: the biggest standard window.
func area(_ w: AXUIElement) -> Double {
    guard let v = attr(w, kAXSizeAttribute) else { return 0 }
    var s = CGSize.zero; AXValueGetValue(v as! AXValue, .cgSize, &s); return s.width * s.height
}
guard let win = windows().filter({ str($0, kAXSubroleAttribute) == "AXStandardWindow" }).max(by: { area($0) < area($1) }) else {
    print("No \(appName) window on this desktop. Bring it here and start again."); exit(1)
}
log("grabbed \(appName) window \"\(str(win, kAXTitleAttribute) ?? "")\"")

var notes = 0
var kinds: [String: Int] = [:]
var observer: AXObserver?
let cb: AXObserverCallback = { _, _, note, _ in
    notes += 1
    kinds[note as String, default: 0] += 1
}
guard AXObserverCreate(pid, cb, &observer) == .success, let obs = observer else { print("AXObserverCreate failed"); exit(1) }
let wanted = [kAXValueChangedNotification, kAXUIElementDestroyedNotification, kAXCreatedNotification,
              kAXTitleChangedNotification, "AXLiveRegionChanged", "AXLiveRegionCreated", "AXLayoutChanged",
              kAXSelectedChildrenChangedNotification, kAXFocusedUIElementChangedNotification]
var added: [String] = []
for n in wanted {
    // Register on the app root so notifications from any element in it arrive.
    if AXObserverAddNotification(obs, root, n as CFString, nil) == .success { added.append(n.replacingOccurrences(of: "AX", with: "")) }
}
CFRunLoopAddSource(CFRunLoopGetCurrent(), AXObserverGetRunLoopSource(obs), .defaultMode)
log("observing: \(added.joined(separator: ", "))")

struct Scan { var ok = false, nodes = 0, stop: [String] = [] }
func scan(_ el: AXUIElement, _ depth: Int, _ s: inout Scan) {
    if s.nodes > 6000 || depth > 80 { return }
    s.nodes += 1
    let role = str(el, kAXRoleAttribute)
    if depth == 0 { s.ok = role != nil }
    if role == "AXButton" {
        for k in [kAXTitleAttribute, kAXDescriptionAttribute] {
            if let t = str(el, k), t.count < 40, t.lowercased().contains("stop") { s.stop.append(t) }
        }
    }
    if let kids = attr(el, kAXChildrenAttribute) as? [AXUIElement] { for k in kids { scan(k, depth + 1, &s) } }
}

NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { _ in
    log("--- desktop switched ---")
}

let start = Date()
var lastLine = ""
Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
    var s = Scan(); scan(win, 0, &s)
    let listed = windows().contains { CFEqual($0, win) }
    let top = kinds.sorted { $0.value > $1.value }.prefix(3).map { "\($0.key.replacingOccurrences(of: "AX", with: ""))×\($0.value)" }.joined(separator: " ")
    let line = "notes \(String(notes).padding(toLength: 4, withPad: " ", startingAt: 0)) listed \(listed ? "yes" : "no ") handle \(s.ok ? "ok  " : "dead") stop \(s.stop.isEmpty ? "-" : s.stop.joined(separator: "/")) nodes \(s.nodes)"
    // Keep the log short: print when something changes, or every 10 s.
    if line != lastLine || notes > 0 || Int(Date().timeIntervalSince(start)) % 10 == 0 { log(line + (top.isEmpty ? "" : "  [\(top)]")) }
    lastLine = line; notes = 0; kinds = [:]
    if Date().timeIntervalSince(start) > seconds { t.invalidate(); log("done"); exit(0) }
}
RunLoop.main.run()
