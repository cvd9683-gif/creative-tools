import AppKit
import Combine
import SwiftUI

/// Derby for Mac's presence on screen: a black pill you can drag anywhere, a tiny race of the chats (LauncherButton).
/// Click it to open or close the dropdown of chats beside it; right-click for Open Derby, Settings and Quit.
@MainActor
final class LauncherModel: ObservableObject {
    @Published var pulse = 0
    @Published var reduceMotion = LauncherModel.systemReduceMotion
    /// DERBY_REDUCE_MOTION=1 checks the Reduce Motion look without changing the Mac's Accessibility setting.
    static var systemReduceMotion: Bool {
        ProcessInfo.processInfo.environment["DERBY_REDUCE_MOTION"] == "1" || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }
    @Published var open = false
    let hub: Hub
    let relaunch = ClaudeRelaunch()
    init(hub: Hub) { self.hub = hub }

    var rows: [Lane] { hub.lanes.filter(\.isRow) }
    func isAway(_ l: Lane) -> Bool { l.key.map(hub.away.contains) ?? false }
    /// Chats we can see: a Claude-app chat on another desktop doesn't count as running or waiting.
    private var seen: [Lane] { rows.filter { !isAway($0) } }
    var working: [Lane] { seen.filter(\.isWorking) }
    var running: Int { working.count }
    /// The chats the pill shows, 4 at most: permission prompts, then working chats (newest reply first, so a chat that
    /// just started always gets a place), then your turn (newest first: the oldest goes to "+N"), then the rest.
    var raceLanes: [Lane] {
        let rank: (Lane) -> Int = { l in self.isAway(l) ? 4 : l.needsPermission ? 0 : l.isWorking ? 1 : l.isYourTurn ? 2 : 3 }
        let started: (Lane) -> Double = { -($0.replyStartedAt ?? 0) }
        let picked = rows.enumerated().sorted { (rank($0.element), started($0.element), $0.offset) < (rank($1.element), started($1.element), $1.offset) }
            .prefix(LauncherButton.maxTracks).map(\.offset).sorted()
        return picked.map { rows[$0] }
    }
    var waiting: Int { seen.filter(\.isYourTurn).count }
    /// The pill's rider: the chat that most recently started working (galloping while it or anything works, standing in
    /// its your-turn pose when nothing does). nil before any chat has worked: Claude's pose, dimmed.
    var pillRider: Lane? {
        (working.isEmpty ? rows : working).filter { $0.replyStartedAt != nil }.max { $0.replyStartedAt! < $1.replyStartedAt! }
    }
    var ready: [String] { hub.ready }
    var unreadable: Int { hub.lanes.filter(\.isUnreadable).count }

    var spoken: String {
        var parts: [String] = []
        if running > 0 { parts.append("\(running) running") }
        if waiting > 0 { parts.append("\(waiting) your turn") }
        if !ready.isEmpty { parts.append("\(ready.count) \(ready.count == 1 ? "receipt" : "receipts") ready") }
        if parts.isEmpty { return rows.isEmpty ? "Derby: no chats yet" : "Derby: nothing running" }
        return "Derby: " + parts.joined(separator: ", ")
    }

    /// The small label on hover: "2 running · 1 your turn".
    var summary: String {
        var parts: [String] = []
        if running > 0 { parts.append("\(running) running") }
        if waiting > 0 { parts.append("\(waiting) your turn") }
        if parts.isEmpty { return rows.isEmpty ? "No chats yet" : "Nothing running" }
        return parts.joined(separator: " · ")
    }
}

/// Never takes focus: clicking the button doesn't pull you out of what you're typing in.
final class ButtonPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Hosts the button and tells a drag (moves it) from a click (opens or closes the window).
final class ButtonHost: NSHostingView<LauncherButton> {
    var onClick: (() -> Void)?
    /// Right-click or Control-click: Open Derby, Settings, Quit Derby (the menu bar icon can hide behind the notch).
    var contextMenu: (() -> NSMenu)?
    var onMove: (() -> Void)?
    var onDragEnd: (() -> Void)?
    private var start: NSPoint = .zero, origin: NSPoint = .zero, dragged = false

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func rightMouseDown(with e: NSEvent) { showMenu(e) }
    private var menuClick = false
    private func showMenu(_ e: NSEvent) {
        guard let m = contextMenu?() else { return }
        NSMenu.popUpContextMenu(m, with: e, for: self)
    }
    override func mouseDown(with e: NSEvent) {
        menuClick = e.modifierFlags.contains(.control)
        if menuClick { showMenu(e); return }
        start = NSEvent.mouseLocation; origin = window?.frame.origin ?? .zero; dragged = false
    }
    override func mouseDragged(with e: NSEvent) {
        if menuClick { return }
        let p = NSEvent.mouseLocation
        if !dragged && hypot(p.x - start.x, p.y - start.y) < 3 { return }
        dragged = true
        window?.setFrameOrigin(NSPoint(x: origin.x + p.x - start.x, y: origin.y + p.y - start.y))
        onMove?()
    }
    override func mouseUp(with e: NSEvent) {
        if menuClick { menuClick = false; return }
        if dragged { onDragEnd?() } else { onClick?() }
    }
}

/// "Tiny race" (Cathy, Dec 3): a fixed black pill with one thin track per chat (4 at most, then "+N"). Each chat is
/// a dot in its silk colour: at the left while idle, gliding slowly while working (by time, never progress), and at
/// the right end glowing bulb-yellow when it's your turn. The pill never changes; only the dots move.
struct LauncherButton: View {
    @ObservedObject var model: LauncherModel
    static let size: CGFloat = 52
    static let width: CGFloat = 124
    static let maxTracks = 4

    var body: some View {
        let shown = model.raceLanes
        ZStack {
            Capsule().fill(Color.black)
            Capsule().strokeBorder(Color.white.opacity(model.open ? 0.35 : 0.14), lineWidth: 1)
            // Redraw smoothly while something works; otherwise nothing moves.
            // 10 a second: enough for streaks this small, and half the drawing (CPU, Dec 6)
            TimelineView(.animation(minimumInterval: 1.0 / 10, paused: model.reduceMotion || model.running == 0)) { ctx in
                RimRace(lanes: shown, isAway: model.isAway, now: ctx.date, reduceMotion: model.reduceMotion)
            }
            // Derby's rider in the middle (design/riders): the newest working chat's silks, galloping with gallop D while
            // anything works; that chat's your-turn pose when nothing does; Claude's, dimmed, before any chat
            let rider = model.pillRider
            RiderView(service: rider?.service ?? "claude", working: model.running > 0,
                      reduceMotion: model.reduceMotion, streaks: false, fps: 10)
                .frame(width: 37, height: 25)
                .offset(y: -2)
                .opacity(rider == nil ? 0.5 : 1)
            if model.rows.count > shown.count {
                Text("+\(model.rows.count - shown.count)")
                    .font(Fonts.label(9).weight(.bold))
                    .foregroundStyle(Color.white.opacity(0.6))
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, 13)
            }
            // receipts ready to print: a paper ticket with notched sides and the count, inside the left bend
            if !model.ready.isEmpty {
                TicketBadge(count: model.ready.count)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 10)
            }
            PulseRing(token: model.pulse, shape: Capsule())
        }
        .frame(width: Self.width, height: Self.size)
        .opacity(model.rows.isEmpty ? 0.5 : 1)   // no chats: the whole pill dims, with the faint rim and a still horse
        .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
        .frame(width: Self.width + 16, height: Self.size + 16)
        .accessibilityElement()
        .accessibilityLabel(model.spoken)
        .accessibilityAddTraits(.isButton)
    }
}

/// "The rim is the track" (Cathy chose option E, Dec 4; design/pill/pill-options.html). A rounded-rect path 3 px
/// inside the pill's edge; each chat is a short streak in its silk running clockwise, finishing at the top right
/// where the top straight ends. Drawn in the mockup's 124 × 52 units.
private struct RimRace: View {
    let lanes: [Lane]
    let isAway: (Lane) -> Bool
    let now: Date
    let reduceMotion: Bool

    /// M26 3 H98 A23 23 0 0 1 98 49 H26 A23 23 0 0 1 26 3 Z
    static let rim: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 26, y: 3))
        p.addLine(to: CGPoint(x: 98, y: 3))
        p.addArc(center: CGPoint(x: 98, y: 26), radius: 23, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
        p.addLine(to: CGPoint(x: 26, y: 49))
        p.addArc(center: CGPoint(x: 26, y: 26), radius: 23, startAngle: .degrees(90), endAngle: .degrees(270), clockwise: false)
        p.closeSubpath()
        return p
    }()
    static let length: CGFloat = 2 * 72 + .pi * 46
    static let finish: CGFloat = 72          // distance along the rim where the top straight ends
    static let bulb = Color(hex: 0xF5C400)

    var body: some View {
        Canvas { ctx, size in
            ctx.scaleBy(x: size.width / LauncherButton.width, y: size.height / LauncherButton.size)
            ctx.stroke(Self.rim, with: .color(.white.opacity(0.14)), lineWidth: 1.2)
            var turnIndex = 0
            for lane in lanes {
                let away = isAway(lane)
                let turn = (lane.isYourTurn || lane.needsPermission) && !away
                if turn {
                    // several at the finish: lined up backwards along the top straight, 10 px each with 3 px gaps
                    let end = Self.finish - CGFloat(turnIndex) * 13
                    turnIndex += 1
                    let seg = Self.segment(end: end, len: 10)
                    ctx.drawLayer { g in
                        g.addFilter(.shadow(color: Self.bulb.opacity(0.9), radius: 3))
                        g.stroke(seg, with: .color(Self.bulb), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    }
                    continue
                }
                let f = fraction(lane, away: away)
                let seg = Self.segment(end: Self.finish + f * Self.length, len: 14)
                let alpha = away ? 0.45 : lane.isWorking ? 1 : 0.35   // idle chats wait at the start, dimmed
                ctx.stroke(seg, with: .color(Palette.silk(lane.service).opacity(alpha)), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
            }
        }
        .accessibilityHidden(true)
    }

    /// The piece of rim of length `len` ending at distance `end` (wraps past the path's start).
    static func segment(end: CGFloat, len: CGFloat) -> Path {
        let L = length
        var e = end.truncatingRemainder(dividingBy: L); if e <= 0 { e += L }
        let s = e - len
        if s >= 0 { return rim.trimmedPath(from: s / L, to: e / L) }
        var p = rim.trimmedPath(from: (s + L) / L, to: 1)
        p.addPath(rim.trimmedPath(from: 0, to: e / L))
        return p
    }

    /// How far round the rim: by time since the reply started, never progress, and never all the way
    /// (0.82 · (1 − e^(−s/50))). Idle and can't-see chats stay at the start. Reduce Motion: halfway, still.
    private func fraction(_ l: Lane, away: Bool) -> CGFloat {
        guard l.isWorking, !away else { return 0 }
        if reduceMotion { return 0.5 }
        let s = l.replyStartedAt.map { max(0, now.timeIntervalSince1970 - $0 / 1000) } ?? 0
        return 0.82 * CGFloat(1 - exp(-s / 50))
    }
}

/// One soft ring outward, like an incoming call, when a chat becomes your turn. Off with Reduce Motion
/// (the controller doesn't bump the token then).
struct PulseRing<S: Shape>: View {
    let token: Int
    let shape: S
    @State private var phase: CGFloat = 1   // 0 = just fired, 1 = faded out
    var body: some View {
        shape.stroke(Palette.bulb, lineWidth: 2)
            .scaleEffect(1 + phase * 0.35)
            .opacity(Double(1 - phase) * 0.9)
            .allowsHitTesting(false)
            .onChange(of: token) {
                phase = 0
                withAnimation(.easeOut(duration: 0.9)) { phase = 1 }
            }
    }
}

@MainActor
final class LauncherController {
    let model: LauncherModel
    let button: ButtonPanel
    private let host: ButtonHost
    private var dragging = false
    private var firstRun: FirstRunPanel?
    private let dropdown: DropdownModel
    private let dropPanel: FirstRunPanel
    private let dropHost: DropdownHost
    private var bag: Set<AnyCancellable> = []
    /// DERBY_FORCE=dropdown | dropdown-todos | dropdown-hover | dropdown-receipt opens that at launch (screenshots).
    private let forced = ProcessInfo.processInfo.environment["DERBY_FORCE"]
    private static let originKey = "buttonOrigin"
    private var side: CGFloat { LauncherButton.size + 16 }
    private var panelSize: CGSize { CGSize(width: LauncherButton.width + 16, height: side) }

    init(hub: Hub, bell: Bell) {
        model = LauncherModel(hub: hub)
        dropdown = DropdownModel(launcher: model)
        dropHost = DropdownHost(rootView: DropdownView(model: dropdown))
        dropHost.sizingOptions = []   // placeDropdown() sizes the panel (heightAt)
        dropPanel = FirstRunPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        button = ButtonPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        host = ButtonHost(rootView: LauncherButton(model: model))
        host.sizingOptions = []   // the panel is a fixed size
        button.isFloatingPanel = true
        button.level = .floating
        button.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        button.backgroundColor = .clear
        button.isOpaque = false
        button.hasShadow = false
        button.hidesOnDeactivate = false
        button.isReleasedWhenClosed = false
        button.contentView = host
        button.setFrame(NSRect(origin: savedOrigin(), size: panelSize), display: true)
        button.orderFrontRegardless()

        host.onClick = { [weak self] in self?.toggle() }
        setUpDropdown(hub: hub)
        // Esc closes the dropdown while it has the keyboard
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            guard let self, e.keyCode == 53, self.dropPanel.isKeyWindow else { return e }
            self.hideDropdown(); return nil
        }
        host.onMove = { [weak self] in self?.dragging = true; self?.placeDropdown(); self?.placeHint() }
        host.onDragEnd = { [weak self] in self?.dragging = false; self?.keepOnScreen(); self?.saveOrigin() }

        hub.onFinish = { [weak self] _ in
            guard self != nil else { return }
            if !hub.muted { bell.ring() }
        }
        // the hub restarted: reload an open receipt or handoff
        hub.onConnect = { [weak self] in
            guard let self else { return }
            if self.dropdown.receiptWeb.shown != nil { self.dropdown.receiptWeb.load(.receipt) }
            if let k = self.dropdown.sheet { self.dropdown.handoffWeb.load(k) }
        }
        hub.objectWillChange.sink { [weak self] in
            self?.model.objectWillChange.send()
            DispatchQueue.main.async { self?.placeDropdown(); self?.afterChange() }   // after the change lands
        }.store(in: &bag)

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.keepOnScreen(); self?.placeDropdown() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.model.reduceMotion = LauncherModel.systemReduceMotion }
        }
        // DERBY_FORCE=click: the same as clicking the pill once, 3 s after launch (keyboard tests)
        if forced == "click" { DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in self?.toggle() } }
        if forced?.hasPrefix("dropdown") == true {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                guard let self else { return }
                if self.forced == "dropdown-todos" { self.dropdown.expanded = self.model.rows.first(where: { !($0.todos ?? []).isEmpty })?.id }
                if self.forced == "dropdown-hover" { self.dropdown.hovered = self.model.rows.first(where: \.isWorking)?.id }
                if self.forced == "dropdown-print" { self.dropdown.onPrint?() }
                if self.forced == "dropdown-clear" { self.dropdown.onClearReady?() }
                if let f = self.forced, f.hasPrefix("dropdown-open-"), let i = Int(f.dropFirst("dropdown-open-".count)),
                   i < self.model.rows.count { self.dropdown.expanded = self.model.rows[i].id }
                self.showDropdown(takeKeyboard: self.forced == "dropdown-print")
            }
        }
        if FirstRunModel.shouldShow {
            Task { [weak self] in
                // give the hub a moment to come up, then skip the screen if the extension is already there
                for _ in 0..<16 where !(await Hub.isUp()) { try? await Task.sleep(for: .milliseconds(500)) }
                if !FirstRunModel.forced, await FirstRunModel.alreadyInstalled() {
                    UserDefaults.standard.set(true, forKey: FirstRunModel.shownKey)
                    self?.afterFirstRun?()
                    return
                }
                self?.showFirstRun()
            }
        } else {
            // The first-run screen was seen before (or skipped), but Set up Derby may not have been: show it on its own.
            // Async, so main.swift has set afterFirstRun by then.
            DispatchQueue.main.async { [weak self] in self?.afterFirstRun?() }
        }
        // The very first time: say that the pill is Derby.
        if PillHint.shouldShow { DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.showHint() } }
    }

    // MARK: "This is Derby" (the first time only)

    private var hint: FirstRunPanel?

    private func showHint() {
        let host = NSHostingView(rootView: PillHint(pointsRight: !hintOnRight))
        host.sizingOptions = []
        let p = FirstRunPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isFloatingPanel = true
        p.level = .floating
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = false
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        p.ignoresMouseEvents = true
        p.contentView = host
        hint = p
        placeHint()
        p.orderFrontRegardless()
    }

    /// Beside the pill, toward the middle of the screen, level with it, so it never covers a panel that opens above
    /// or below the pill.
    private var hintOnRight: Bool { button.frame.midX < screen.visibleFrame.midX }
    private func placeHint() {
        guard let p = hint else { return }
        let size = CGSize(width: PillHint.width, height: 44)
        let b = button.frame.insetBy(dx: 8, dy: 8)
        let x = hintOnRight ? b.maxX + 6 : b.minX - 6 - size.width
        p.setFrame(NSRect(x: x, y: b.midY - size.height / 2, width: size.width, height: size.height), display: true)
        p.contentView?.frame = NSRect(origin: .zero, size: size)
    }

    private func hideHint() {
        guard let p = hint else { return }
        p.orderOut(nil); hint = nil
        UserDefaults.standard.set(true, forKey: PillHint.shownKey)
    }

    // MARK: position

    private func savedOrigin() -> NSPoint {
        if let a = UserDefaults.standard.array(forKey: Self.originKey) as? [Double], a.count == 2 {
            let p = NSPoint(x: a[0], y: a[1])
            if NSScreen.screens.contains(where: { $0.visibleFrame.insetBy(dx: -4, dy: -4).contains(NSRect(origin: p, size: panelSize)) }) { return p }
        }
        let v = (NSScreen.screens.first ?? NSScreen.main!).visibleFrame
        return NSPoint(x: v.maxX - panelSize.width - 16, y: v.minY + 16)   // bottom-right corner
    }

    private func saveOrigin() {
        UserDefaults.standard.set([Double(button.frame.minX), Double(button.frame.minY)], forKey: Self.originKey)
    }

    private var screen: NSScreen {
        NSScreen.screens.first(where: { $0.frame.contains(NSPoint(x: button.frame.midX, y: button.frame.midY)) }) ?? NSScreen.screens.first ?? NSScreen.main!
    }

    /// After a drag or a display change, pull the button fully back onto a screen.
    private func keepOnScreen() {
        let v = screen.visibleFrame
        var f = button.frame
        f.origin.x = min(max(f.minX, v.minX), v.maxX - f.width)
        f.origin.y = min(max(f.minY, v.minY), v.maxY - f.height)
        button.setFrame(f, display: true)
    }

    /// A panel of this size beside the button, toward the middle of the screen, kept on screen.
    private func besideButton(width w: CGFloat, height: CGFloat) -> NSRect {
        let v = screen.visibleFrame, b = button.frame.insetBy(dx: 8, dy: 8), gap: CGFloat = 10
        let roomAbove = v.maxY - b.maxY - gap, roomBelow = b.minY - v.minY - gap
        let above = b.midY < v.midY
        let h = min(height, max(above ? roomAbove : roomBelow, 240))
        var x = b.midX > v.midX ? b.maxX - w : b.minX
        var y = above ? b.maxY + gap : b.minY - gap - h
        x = min(max(x, v.minX + 8), v.maxX - w - 8)
        y = min(max(y, v.minY + 8), v.maxY - h - 8)
        return NSRect(x: x, y: y, width: w, height: h)
    }

    /// Once, beside the button: "See your web chats too" (FirstRun.swift). Also from the right-click menu,
    /// so someone who pressed Not now can still add the extension (user test, Dec 7).
    func showFirstRun() {
        let fr = FirstRunModel()
        let host = NSHostingView(rootView: FirstRunView(model: fr, root: model.hub.root))
        host.sizingOptions = []   // place() sizes the panel (heightAt), so the host can't shrink it again
        let panel = FirstRunPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.contentView = host
        let place = { [weak self, weak panel] in
            guard let self, let panel else { return }
            // measured at the panel's width, so wrapped lines (and the footer) aren't cut off
            let size = CGSize(width: FirstRunView.width, height: heightAt(FirstRunView.width, FirstRunView(model: fr, root: self.model.hub.root)))
            let v = self.screen.visibleFrame, b = self.button.frame.insetBy(dx: 8, dy: 8)
            var x = b.midX > v.midX ? b.maxX - size.width : b.minX
            var y = b.midY < v.midY ? b.maxY + 10 : b.minY - 10 - size.height
            x = min(max(x, v.minX + 8), v.maxX - size.width - 8)
            y = min(max(y, v.minY + 8), v.maxY - size.height - 8)
            panel.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
            panel.contentView?.frame = NSRect(origin: .zero, size: size)
        }
        fr.onClose = { [weak self] in self?.firstRun?.orderOut(nil); self?.firstRun = nil; self?.afterFirstRun?() }
        // "Connected…" and the Safari screen have other heights: re-fit when they change
        fr.onResize = { DispatchQueue.main.async { place() } }
        firstRun = panel
        place()
        panel.orderFrontRegardless()
    }

    /// Called when the first-run screen closes, or is skipped: the setup screen comes next (main.swift).
    var afterFirstRun: (() -> Void)?
    private var setupPanel: FirstRunPanel?

    /// "Set up Derby" beside the button (Setup.swift).
    func showSetup(_ m: SetupModel) {
        setupPanel?.orderOut(nil)
        firstRun?.orderOut(nil); firstRun = nil
        hideDropdown()
        let host = NSHostingView(rootView: SetupView(model: m))
        host.sizingOptions = []
        let panel = FirstRunPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.contentView = host
        let place = { [weak self, weak panel] in
            guard let self, let panel else { return }
            let f = self.besideButton(width: SetupView.width, height: heightAt(SetupView.width, SetupView(model: m)))
            panel.setFrame(f, display: true)
            panel.contentView?.frame = NSRect(origin: .zero, size: f.size)
        }
        m.onResize = { DispatchQueue.main.async { place() } }
        m.onClose = { [weak self] in self?.setupPanel?.orderOut(nil); self?.setupPanel = nil }
        setupPanel = panel
        place()
        panel.orderFrontRegardless()
        panel.makeKey()   // you asked for it (or it follows the first run you just closed): the key field can take typing
    }

    // MARK: dropdown

    private func setUpDropdown(hub: Hub) {
        let p = dropPanel
        p.isFloatingPanel = true
        p.level = .floating
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = true
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        p.contentView = dropHost
        dropdown.onOpen = { lane in hub.open(lane) }
        // End and Print: the receipt prints at the bottom of the main list (the hub opens it; nothing to switch to).
        // Handoff opens the editor as a sheet in this same window.
        dropdown.onEnd = { lane in hub.end(lane) }
        dropdown.onHandoff = { [weak self] lane in self?.dropdown.sheet = .handoff(lane.id) }
        // Print: every ready receipt, one after another, in the same spot. Ends nothing.
        dropdown.onPrint = { hub.act("print", []) }
        dropdown.onClearReady = { hub.act("clearReady", []) }
        // the list again, with the receipt back in its slot if one was showing (the sheet publisher reloads it)
        dropdown.handoffWeb.onHandoffClosed = { [weak self] in self?.dropdown.sheet = nil }
        dropdown.receiptWeb.onMakeHandoff = { [weak self] in if let id = hub.receiptLane { self?.dropdown.sheet = .handoff(id) } }
        // The receipt's page loads the first time a receipt opens and then stays loaded: the next receipt prints in it
        // live, and a handoff opening and closing over it doesn't reload it or replay the print.
        hub.$receiptOpen.sink { [weak self] open in if open { self?.dropdown.receiptWeb.show(.receipt) } }.store(in: &bag)
        for p in [dropdown.$shownSheet.map { _ in () }.eraseToAnyPublisher(), hub.$receiptOpen.map { _ in () }.eraseToAnyPublisher(),
                  dropdown.receiptWeb.$height.map { _ in () }.eraseToAnyPublisher(), dropdown.receiptWeb.$ready.map { _ in () }.eraseToAnyPublisher(),
                  dropdown.handoffWeb.$height.map { _ in () }.eraseToAnyPublisher()] {
            p.sink { [weak self] in DispatchQueue.main.async { self?.placeDropdown() } }.store(in: &bag)
        }
        dropdown.onAnswer = { lane, decision in hub.answer(lane, decision) }
        dropdown.onAssign = { lane, id, name in hub.assign(lane, projectId: id, name: name) }
        dropdown.$expanded.sink { [weak self] _ in DispatchQueue.main.async { self?.placeDropdown() } }.store(in: &bag)
        model.relaunch.objectWillChange.sink { [weak self] _ in DispatchQueue.main.async { self?.placeDropdown() } }.store(in: &bag)
    }

    private func placeDropdown() {
        guard dropPanel.isVisible else { return }
        let w = DropdownView.width(for: dropdown)
        let f = besideButton(width: w, height: heightAt(w, DropdownView(model: dropdown, measuring: true)))
        dropPanel.setFrame(f, display: true)
        dropHost.frame = NSRect(origin: .zero, size: f.size)
    }

    /// `takeKeyboard`: only when you opened it yourself (pill click, menu), so ⌘Q and Esc reach Derby. Never for a
    /// permission prompt opening by itself: that must not take your typing.
    private func showDropdown(takeKeyboard: Bool = false) {
        firstRun?.orderOut(nil); firstRun = nil   // the first-run note sits in the same spot; it'll show next launch
        model.open = true
        dropPanel.alphaValue = 1
        dropPanel.orderFrontRegardless()
        if takeKeyboard { dropPanel.makeKey() }
        placeDropdown()
    }
    /// Closing the dropdown while a receipt shows puts it back on the ready list: only Done takes a receipt away.
    private func hideDropdown() {
        if model.open, model.hub.receiptOpen { model.hub.act("receiptLater", []) }
        model.open = false; dropdown.expanded = nil; dropdown.sheet = nil; dropPanel.orderOut(nil)
    }

    /// After each hub update: the hover label, and a lane that newly needs permission opens by itself.
    private var askedBefore: Set<String> = []
    private var autoOpened: String?
    private var wasLit = false
    private func afterChange() {
        host.toolTip = model.summary
        // one pulse when the bulb lights (dark → lit), not again while it stays lit
        let lit = model.waiting > 0
        if lit && !wasLit && !model.reduceMotion { model.pulse += 1 }
        wasLit = lit
        for lane in model.rows {
            guard let p = lane.permission, !askedBefore.contains(p.id) else { continue }
            askedBefore.insert(p.id)
            dropdown.expanded = lane.id
            autoOpened = lane.id
            dropdown.sheet = nil   // a permission prompt comes before a receipt or handoff
            showDropdown()
        }
        // answered (here or in Terminal): close the lane it opened, unless you've opened another one since
        if let id = autoOpened, model.rows.first(where: { $0.id == id })?.permission == nil {
            if dropdown.expanded == id { dropdown.expanded = nil }
            autoOpened = nil
        }
    }

    /// Click, not hover (Cathy, Dec 3): the button opens the dropdown and closes it again. Nothing opens by itself
    /// except a permission prompt.
    private func toggle() {
        hideHint()   // you found it
        if dropPanel.isVisible { hideDropdown() } else { showDropdown(takeKeyboard: true) }
    }

    var contextMenu: (() -> NSMenu)? {
        get { host.contextMenu }
        set { host.contextMenu = newValue }
    }

    /// From the menu bar: open Derby.
    func showPinned() { showDropdown(takeKeyboard: true) }
    /// End session (right-click menu only): ends every chat and prints all their receipts, one after another.
    func endSession() {
        model.hub.act("endSession", [])
        showDropdown(takeKeyboard: true)
    }
}

/// One line pointing at the pill, the first time Derby opens: a new person doesn't know the pill is the app.
/// It stays until you click the pill.
struct PillHint: View {
    static let shownKey = "pillHintShown"
    static var shouldShow: Bool { ProcessInfo.processInfo.environment["DERBY_FORCE"] == "hint" || !UserDefaults.standard.bool(forKey: shownKey) }
    static let width: CGFloat = 300
    let pointsRight: Bool   // the pill is to the right of the hint

    var body: some View {
        HStack(spacing: 0) {
            if !pointsRight { arrow.rotationEffect(.degrees(180)) }
            Text("This is Derby. Click it to see your chats")
                .font(Fonts.label(13, .bold)).foregroundStyle(Carn.ink)
                .lineLimit(1).fixedSize()
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Carn.raised))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Carn.line, lineWidth: 2))
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Carn.shadow).offset(y: 2))
            if pointsRight { arrow }
        }
        .frame(width: Self.width, height: 44, alignment: pointsRight ? .trailing : .leading)
        .accessibilityElement(children: .combine)
    }

    /// A small ink triangle pointing at the pill.
    private var arrow: some View {
        Path { p in p.move(to: CGPoint(x: 0, y: 0)); p.addLine(to: CGPoint(x: 9, y: 7)); p.addLine(to: CGPoint(x: 0, y: 14)); p.closeSubpath() }
            .fill(Carn.ink).frame(width: 9, height: 14).offset(x: -1)
    }
}


/// A paper ticket: notched sides, the count of ready receipts on it.
struct TicketBadge: View {
    let count: Int
    var body: some View {
        ZStack {
            TicketShape().fill(Carn.white, style: FillStyle(eoFill: true))
            Text("\(count)").font(Fonts.wordmark(10)).foregroundStyle(Carn.onBulb)
        }
        .frame(width: 20, height: 13)
        .rotationEffect(.degrees(-10))
        .accessibilityHidden(true)
    }
}

struct TicketShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path(roundedRect: r, cornerRadius: 1.5)
        let n = r.height * 0.22   // notch radius, a half circle cut from each side
        p.addEllipse(in: CGRect(x: r.minX - n, y: r.midY - n, width: 2 * n, height: 2 * n))
        p.addEllipse(in: CGRect(x: r.maxX - n, y: r.midY - n, width: 2 * n, height: 2 * n))
        return p
    }
}
