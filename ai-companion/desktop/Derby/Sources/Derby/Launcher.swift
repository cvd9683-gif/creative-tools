import AppKit
import Combine
import SwiftUI

/// Derby for Mac's presence on screen: a small black horse button you can drag anywhere. It says two things at once:
/// the horse is the AI (gallops while any chat works), the bulb is you (the button grows into a pill with a lit bulb
/// and the number of chats waiting on you). Click it to open or close the dropdown of chats beside it; End and
/// "Open full Derby" open the full Derby window (receipts live there).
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
    init(hub: Hub) { self.hub = hub }

    var rows: [Lane] { hub.lanes.filter(\.isRow) }
    func isAway(_ l: Lane) -> Bool { l.key.map(hub.away.contains) ?? false }
    /// Chats we can see: a Claude-app chat on another desktop doesn't count as running or waiting.
    private var seen: [Lane] { rows.filter { !isAway($0) } }
    var working: [Lane] { seen.filter(\.isWorking) }
    var running: Int { working.count }
    var waiting: Int { seen.filter(\.isYourTurn).count }
    var unreadable: Int { hub.lanes.filter(\.isUnreadable).count }
    /// Horse = the AI: it wears the silks of a working chat if there is one.
    var lead: Lane? { working.first ?? seen.first(where: \.isYourTurn) ?? rows.first }
    /// Bulb = you: the button is a pill while any chat waits on you.
    var wide: Bool { waiting > 0 }

    var spoken: String {
        var parts: [String] = []
        if running > 0 { parts.append("\(running) running") }
        if waiting > 0 { parts.append("\(waiting) your turn") }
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
    var onMove: (() -> Void)?
    var onDragEnd: (() -> Void)?
    private var start: NSPoint = .zero, origin: NSPoint = .zero, dragged = false

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with e: NSEvent) {
        start = NSEvent.mouseLocation; origin = window?.frame.origin ?? .zero; dragged = false
    }
    override func mouseDragged(with e: NSEvent) {
        let p = NSEvent.mouseLocation
        if !dragged && hypot(p.x - start.x, p.y - start.y) < 3 { return }
        dragged = true
        window?.setFrameOrigin(NSPoint(x: origin.x + p.x - start.x, y: origin.y + p.y - start.y))
        onMove?()
    }
    override func mouseUp(with e: NSEvent) {
        if dragged { onDragEnd?() } else { onClick?() }
    }
}

struct LauncherButton: View {
    @ObservedObject var model: LauncherModel
    static let size: CGFloat = 52
    /// How much wider the button gets while a chat is your turn (room for the bulb and its number).
    static let extra: CGFloat = 34

    var body: some View {
        let lead = model.lead
        ZStack {
            Capsule().fill(Color.black)
            Capsule().strokeBorder(Color.white.opacity(model.open ? 0.35 : 0.14), lineWidth: 1)
            HStack(spacing: 0) {
                VStack(spacing: 2) {
                    HorseView(silk: lead.map { Palette.silk($0.service) } ?? Palette.inkMuted,
                              galloping: model.running > 0, reduceMotion: model.reduceMotion)
                        .frame(width: 38, height: 26)
                    // Reduce Motion: the horse can't gallop, so three silk ticks say "running".
                    if model.reduceMotion && model.running > 0 { RunningTicks(lanes: model.working) }
                }
                .frame(width: Self.size)
                .opacity(model.rows.isEmpty ? 0.55 : 1)
                if model.wide {
                    HStack(spacing: 5) {
                        BulbView().frame(width: 10, height: 10)
                        Text("\(model.waiting)")
                            .font(Fonts.wordmark(17))
                            .foregroundStyle(Palette.ink)
                            .monospacedDigit()
                    }
                    .frame(width: Self.extra, alignment: .leading)
                    .offset(x: -6)
                }
            }
            PulseRing(token: model.pulse, shape: Capsule())
        }
        .frame(width: Self.size + (model.wide ? Self.extra : 0), height: Self.size)
        .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
        .frame(width: Self.size + 16 + (model.wide ? Self.extra : 0), height: Self.size + 16)
        .accessibilityElement()
        .accessibilityLabel(model.spoken)
        .accessibilityAddTraits(.isButton)
    }
}

/// Three short ticks in the silks of the working chats: "running" without motion.
struct RunningTicks: View {
    let lanes: [Lane]
    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<3, id: \.self) { i in
                Capsule().fill(lanes.isEmpty ? Palette.inkMuted : Palette.silk(lanes[i % lanes.count].service))
                    .frame(width: 6, height: 2)
            }
        }
        .accessibilityHidden(true)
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

    init(hub: Hub, bell: Bell) {
        model = LauncherModel(hub: hub)
        dropdown = DropdownModel(launcher: model)
        dropHost = DropdownHost(rootView: DropdownView(model: dropdown))
        dropHost.sizingOptions = []   // placeDropdown() sizes the panel (heightAt)
        dropPanel = FirstRunPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        button = ButtonPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        host = ButtonHost(rootView: LauncherButton(model: model))
        host.sizingOptions = []   // the controller sizes the panel (fitWidth), so the pill can grow to the left
        button.isFloatingPanel = true
        button.level = .floating
        button.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        button.backgroundColor = .clear
        button.isOpaque = false
        button.hasShadow = false
        button.hidesOnDeactivate = false
        button.isReleasedWhenClosed = false
        button.contentView = host
        button.setFrame(NSRect(origin: savedOrigin(), size: CGSize(width: side, height: side)), display: true)
        button.orderFrontRegardless()

        host.onClick = { [weak self] in self?.toggle() }
        setUpDropdown(hub: hub)
        host.onMove = { [weak self] in self?.dragging = true; self?.placeDropdown() }
        host.onDragEnd = { [weak self] in self?.dragging = false; self?.keepOnScreen(); self?.saveOrigin() }

        hub.onFinish = { [weak self] _ in
            guard let self else { return }
            if !self.model.reduceMotion { self.model.pulse += 1 }
            if !hub.muted { bell.ring() }
        }
        // the hub restarted: reload an open receipt or handoff
        hub.onConnect = { [weak self] in if let self, let k = self.dropdown.sheet { self.dropdown.web.load(k) } }
        hub.objectWillChange.sink { [weak self] in
            self?.model.objectWillChange.send()
            DispatchQueue.main.async { self?.fitWidth(); self?.placeDropdown(); self?.afterChange() }   // after the change lands
        }.store(in: &bag)

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.keepOnScreen(); self?.placeDropdown() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.model.reduceMotion = LauncherModel.systemReduceMotion }
        }
        if forced?.hasPrefix("dropdown") == true {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                guard let self else { return }
                if self.forced == "dropdown-todos" { self.dropdown.expanded = self.model.rows.first(where: { !($0.todos ?? []).isEmpty })?.id }
                if self.forced == "dropdown-hover" { self.dropdown.hovered = self.model.rows.first(where: \.isWorking)?.id }
                if self.forced == "dropdown-receipt" { self.dropdown.sheet = .receipt }
                if let f = self.forced, f.hasPrefix("dropdown-open-"), let i = Int(f.dropFirst("dropdown-open-".count)),
                   i < self.model.rows.count { self.dropdown.expanded = self.model.rows[i].id }
                self.showDropdown()
            }
        }
        if FirstRunModel.shouldShow {
            Task { [weak self] in
                // give the hub a moment to come up, then skip the screen if the extension is already there
                for _ in 0..<16 where !(await Hub.isUp()) { try? await Task.sleep(for: .milliseconds(500)) }
                if !FirstRunModel.forced, await FirstRunModel.alreadyInstalled() {
                    UserDefaults.standard.set(true, forKey: FirstRunModel.shownKey)
                    return
                }
                self?.showFirstRun()
            }
        }
    }

    // MARK: position

    private func savedOrigin() -> NSPoint {
        if let a = UserDefaults.standard.array(forKey: Self.originKey) as? [Double], a.count == 2 {
            let p = NSPoint(x: a[0], y: a[1])
            if NSScreen.screens.contains(where: { $0.visibleFrame.insetBy(dx: -4, dy: -4).contains(NSRect(origin: p, size: CGSize(width: side, height: side))) }) { return p }
        }
        let v = (NSScreen.screens.first ?? NSScreen.main!).visibleFrame
        return NSPoint(x: v.maxX - side - 16, y: v.minY + 16)   // bottom-right corner
    }

    /// Saves where the round button sits, even while it's a pill.
    private func saveOrigin() {
        let x = growsLeft && button.frame.width > side ? button.frame.maxX - side : button.frame.minX
        UserDefaults.standard.set([Double(x), Double(button.frame.minY)], forKey: Self.originKey)
    }

    /// The pill grows toward the middle of the screen, so a button in the right half grows to the left.
    private var growsLeft: Bool { button.frame.midX > screen.visibleFrame.midX }

    /// Round when nobody's waiting, a pill while a chat is your turn.
    private func fitWidth() {
        let w = side + (model.wide ? LauncherButton.extra : 0)
        guard button.frame.width != w else { return }
        var f = button.frame
        if growsLeft { f.origin.x = f.maxX - w }
        f.size.width = w
        button.setFrame(f, display: true)
        if !dragging { keepOnScreen() }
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

    /// Once, beside the button: "See your web chats too" (FirstRun.swift).
    private func showFirstRun() {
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
        fr.onClose = { [weak self] in self?.firstRun?.orderOut(nil); self?.firstRun = nil }
        // "Connected…" and the Safari screen have other heights: re-fit when they change
        fr.onResize = { DispatchQueue.main.async { place() } }
        firstRun = panel
        place()
        panel.orderFrontRegardless()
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
        // End prints the receipt and Handoff opens the editor, both as a sheet in this same window
        dropdown.onEnd = { [weak self] lane in hub.end(lane); self?.dropdown.sheet = .receipt }
        dropdown.onHandoff = { [weak self] lane in self?.dropdown.sheet = .handoff(lane.id) }
        dropdown.$sheet.sink { [weak self] kind in
            guard let self else { return }
            if let kind { self.dropdown.web.load(kind) }
            DispatchQueue.main.async { self.placeDropdown() }
        }.store(in: &bag)
        dropdown.web.$height.sink { [weak self] _ in DispatchQueue.main.async { self?.placeDropdown() } }.store(in: &bag)
        dropdown.onAnswer = { lane, decision in hub.answer(lane, decision) }
        dropdown.onAssign = { lane, id, name in hub.assign(lane, projectId: id, name: name) }
        dropdown.$expanded.sink { [weak self] _ in DispatchQueue.main.async { self?.placeDropdown() } }.store(in: &bag)
    }

    private func placeDropdown() {
        guard dropPanel.isVisible else { return }
        let w = DropdownView.width(for: dropdown)
        let f = besideButton(width: w, height: heightAt(w, DropdownView(model: dropdown, measuring: true)))
        dropPanel.setFrame(f, display: true)
        dropHost.frame = NSRect(origin: .zero, size: f.size)
    }

    private func showDropdown() {
        firstRun?.orderOut(nil); firstRun = nil   // the first-run note sits in the same spot; it'll show next launch
        model.open = true
        dropPanel.alphaValue = 1
        dropPanel.orderFrontRegardless()
        placeDropdown()
    }
    private func hideDropdown() { model.open = false; dropdown.expanded = nil; dropdown.sheet = nil; dropPanel.orderOut(nil) }

    /// After each hub update: the hover label, and a lane that newly needs permission opens by itself.
    private var askedBefore: Set<String> = []
    private var autoOpened: String?
    private func afterChange() {
        host.toolTip = model.summary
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
    private func toggle() { if dropPanel.isVisible { hideDropdown() } else { showDropdown() } }

    /// From the menu bar: open Derby.
    func showPinned() { showDropdown() }
}
