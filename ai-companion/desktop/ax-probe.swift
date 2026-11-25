// Derby desktop check (Step 0 of desktop/HANDOFF.md). Run on your Mac:
//
//     swift ai-companion/desktop/ax-probe.swift
//
// Open the Claude desktop app with a chat on screen, and a ChatGPT chat in your browser. The first run asks for
// Accessibility permission for your Terminal app: allow it in System Settings → Privacy & Security →
// Accessibility, then run the script again.
//
// It only READS what each app shows to screen readers. It never clicks or types. Chat text is NOT copied into
// the report: long text is replaced by its length, so the report is safe to share. Short labels (buttons,
// headings, under 40 characters) are kept, because that's how Derby will recognise the Stop button.
//
// Only text inside a window's web content (AXWebArea) counts toward the verdict. Menus, recent-history items
// and window chrome are ignored, because they made every app look "readable" on the first run.
//
// The report is written to ~/Desktop/derby-ax-report.txt.

import AppKit
import ApplicationServices
import Foundation

// Exact app names. Prefix matching caught helper processes and an unrelated "Grok Bot" app on the first run.
let targets: [String: String] = [
    "Claude": "Claude app", "ChatGPT": "ChatGPT app", "Grok": "Grok app",
    "Arc": "Arc", "Google Chrome": "Chrome", "Safari": "Safari",
]
let maxNodes = 8000
let maxDepth = 80

func attr(_ el: AXUIElement, _ name: String) -> AnyObject? {
    var v: AnyObject?
    return AXUIElementCopyAttributeValue(el, name as CFString, &v) == .success ? v : nil
}
func str(_ el: AXUIElement, _ name: String) -> String? {
    guard let v = attr(el, name) else { return nil }
    if let s = v as? String { return s.isEmpty ? nil : s }
    return nil
}
func safe(_ s: String) -> String {
    let one = s.replacingOccurrences(of: "\n", with: " ")
    return one.count < 40 ? "\"\(one)\"" : "[text, \(s.count) chars]"
}

let trusted = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
if !trusted {
    print("Accessibility permission is needed. Allow your Terminal app in System Settings → Privacy & Security → Accessibility, then run this again.")
    exit(1)
}

struct Walk {
    var nodes = 0, webAreas = 0, webText = 0, webLong = 0
    var stopButtons: [String] = []
    var windowTitles: [String] = []
    var lines: [String] = []
}

func walk(_ el: AXUIElement, _ depth: Int, inWeb: Bool, _ w: inout Walk) {
    if w.nodes >= maxNodes || depth > maxDepth { return }
    w.nodes += 1
    let role = str(el, kAXRoleAttribute) ?? "?"
    let sub = str(el, kAXSubroleAttribute)
    let web = inWeb || role == "AXWebArea"
    if role == "AXWebArea" { w.webAreas += 1 }
    if role == "AXWindow" { w.windowTitles.append(safe(str(el, kAXTitleAttribute) ?? "")) }
    let bits = [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute, "AXDOMIdentifier", "AXIdentifier", "AXDOMClassList"]
        .compactMap { k -> String? in
            if k == "AXDOMClassList", let list = attr(el, k) as? [String], !list.isEmpty { return "class=\(list.prefix(4).joined(separator: "."))" }
            guard let s = str(el, k) else { return nil }
            if k == kAXValueAttribute || k == kAXTitleAttribute || k == kAXDescriptionAttribute {
                if web {
                    w.webText += 1
                    if s.count >= 40 { w.webLong += 1 }
                }
                if role == "AXButton" && s.lowercased().contains("stop") { w.stopButtons.append(s) }
            }
            return "\(k.replacingOccurrences(of: "AX", with: ""))=\(safe(s))"
        }
    // Menus are huge and never hold chats; skip them in the report.
    if role == "AXMenuBar" { w.lines.append(String(repeating: "  ", count: min(depth, 30)) + "AXMenuBar (skipped)"); return }
    w.lines.append(String(repeating: "  ", count: min(depth, 30)) + role + (sub.map { "/\($0)" } ?? "") + (bits.isEmpty ? "" : "  " + bits.joined(separator: "  ")))
    if let kids = attr(el, kAXChildrenAttribute) as? [AXUIElement] { for k in kids { walk(k, depth + 1, inWeb: web, &w) } }
}

var report = "Derby desktop check, \(Date())\n"
let apps = NSWorkspace.shared.runningApplications.filter { app in
    guard let n = app.localizedName else { return false }
    return targets[n] != nil && app.activationPolicy == .regular
}
let running = Set(apps.compactMap { $0.localizedName })
for (n, label) in targets.sorted(by: { $0.value < $1.value }) where !running.contains(n) {
    let line = "\n=== \(label): not running ==="
    print(line); report += line + "\n"
}
if apps.isEmpty { print("None of the target apps is running."); exit(1) }

for app in apps {
    let name = app.localizedName ?? "?"
    let root = AXUIElementCreateApplication(app.processIdentifier)
    // Electron/Chromium apps (the Claude app, Arc, Chrome) hide their page from Accessibility unless asked.
    // Electron listens for AXManualAccessibility; Chrome-based browsers for AXEnhancedUserInterface.
    let manual = AXUIElementSetAttributeValue(root, "AXManualAccessibility" as CFString, kCFBooleanTrue)
    let enhanced = AXUIElementSetAttributeValue(root, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)

    // Chromium builds the page tree lazily after the switch, so walk again until it stops growing (max ~8 s).
    var w = Walk()
    var last = -1
    for _ in 0..<4 {
        Thread.sleep(forTimeInterval: 2)
        w = Walk()
        walk(root, 0, inWeb: false, &w)
        if w.nodes == last { break }
        last = w.nodes
    }

    let readable = w.webLong >= 2
    let summary = """

    === \(targets[name]!) (\(app.bundleIdentifier ?? "?")) ===
    Accessibility switches: manual \(manual == .success ? "accepted" : "refused (\(manual.rawValue))"), enhanced \(enhanced == .success ? "accepted" : "refused (\(enhanced.rawValue))")
    Windows visible to Accessibility: \(w.windowTitles.count)\(w.windowTitles.isEmpty ? "" : " (" + w.windowTitles.joined(separator: ", ") + ")")
    Web areas: \(w.webAreas). Elements seen: \(w.nodes)\(w.nodes >= maxNodes ? " (stopped at the limit)" : "")
    Text inside web content: \(w.webText) elements, \(w.webLong) long blocks (likely messages)
    Stop buttons visible now: \(w.stopButtons.isEmpty ? "none" : w.stopButtons.joined(separator: ", "))
    Verdict: \(readable ? "chat text readable" : w.webAreas == 0 ? "NOT readable: no web content exposed" : "NOT readable: web content is there but empty")
    """
    print(summary)
    report += summary + "\n\n" + w.lines.joined(separator: "\n") + "\n"
}

let out = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop/derby-ax-report.txt")
try? report.write(to: out, atomically: true, encoding: .utf8)
print("\nFull report: \(out.path)")
print("Run it once while a reply is being written too, to see whether a Stop button shows up.")
