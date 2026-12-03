import AppKit
import Combine
import SwiftUI

/// Derby for Mac's presence on screen: a small black horse button you can drag anywhere. Its horse gallops while a
/// chat works and stands at a lit bulb when one is your turn. Hover it to open the full Derby window beside it;
/// click it to keep the window open.
@MainActor
final class LauncherModel: ObservableObject {
    @Published var pulse = 0
    @Published var reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    @Published var pinned = false
    let hub: Hub
    init(hub: Hub) { self.hub = hub }

    var rows: [Lane] { hub.lanes.filter(\.isRow) }
    var yourTurn: Lane? { rows.first(where: \.isYourTurn) }
    var running: Int { rows.filter(\.isWorking).count }
    /// The horse wears the silks of the chat that matters most right now.
    var lead: Lane? { yourTurn ?? rows.first(where: \.isWorking) ?? rows.first }

    var spoken: String {
        if let t = yourTurn { return "Derby: your turn, \(t.label)" }
        if running > 0 { return "Derby: \(running) running" }
        return rows.isEmpty ? "Derby: no chats yet" : "Derby: nothing running"
    }
}

/// Never takes focus: clicking the button doesn't pull you out of what you're typing in.
final class ButtonPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Hosts the button and tells a drag (moves it) from a click (pins the window open).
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

    var body: some View {
        let lead = model.lead
        ZStack {
            Circle().fill(Color.black)
            Circle().strokeBorder(Color.white.opacity(model.pinned ? 0.35 : 0.14), lineWidth: 1)
            HorseView(silk: lead.map { Palette.silk($0.service) } ?? Palette.inkMuted,
                      // a chat waiting on you has arrived: its horse stands at the bulb
                      galloping: model.yourTurn == nil && model.running > 0, reduceMotion: model.reduceMotion)
                .frame(width: 38, height: 26)
                .offset(x: model.yourTurn != nil ? -4 : 0, y: 1)
                .opacity(model.rows.isEmpty ? 0.55 : 1)
            if model.yourTurn != nil {
                BulbView().frame(width: 9, height: 9).offset(x: 17, y: 4)
            }
            PulseRing(token: model.pulse, shape: Circle())
        }
        .frame(width: Self.size, height: Self.size)
        .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
        .frame(width: Self.size + 16, height: Self.size + 16)
        .accessibilityElement()
        .accessibilityLabel(model.spoken)
        .accessibilityAddTraits(.isButton)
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
    let lawn = LawnWindow()
    private let host: ButtonHost
    private var timer: Timer?
    private var hoverSince: Date?, leftSince: Date?
    private var dragging = false
    private var bag: Set<AnyCancellable> = []
    /// DERBY_FORCE=open shows the window pinned at launch (screenshots, design review).
    private let forced = ProcessInfo.processInfo.environment["DERBY_FORCE"]
    private static let originKey = "buttonOrigin"
    private var side: CGFloat { LauncherButton.size + 16 }

    init(hub: Hub, bell: Bell) {
        model = LauncherModel(hub: hub)
        button = ButtonPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        host = ButtonHost(rootView: LauncherButton(model: model))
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

        host.onClick = { [weak self] in self?.togglePinned() }
        host.onMove = { [weak self] in self?.dragging = true; self?.placeLawn() }
        host.onDragEnd = { [weak self] in self?.dragging = false; self?.keepOnScreen(); self?.saveOrigin() }
        lawn.onHeight = { [weak self] in self?.placeLawn() }

        hub.onFinish = { [weak self] _ in
            guard let self else { return }
            if !self.model.reduceMotion { self.model.pulse += 1 }
            if !hub.muted { bell.ring() }
        }
        hub.onConnect = { [weak self] in self?.lawn.reload() }
        hub.objectWillChange.sink { [weak self] in self?.model.objectWillChange.send() }.store(in: &bag)

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.keepOnScreen(); self?.placeLawn() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.model.reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
        }
        if forced == "open" { model.pinned = true; showLawn() }
        timer = Timer.scheduledTimer(withTimeInterval: 1 / 15, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.track() }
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

    /// The window opens beside the button, toward the middle of the screen, and stays on screen.
    private func lawnFrame() -> NSRect {
        let v = screen.visibleFrame, b = button.frame.insetBy(dx: 8, dy: 8), gap: CGFloat = 10
        let w = LawnWindow.width
        let roomAbove = v.maxY - b.maxY - gap, roomBelow = b.minY - v.minY - gap
        let above = b.midY < v.midY
        let h = min(lawn.contentHeight, max(above ? roomAbove : roomBelow, 240))
        var x = b.midX > v.midX ? b.maxX - w : b.minX
        var y = above ? b.maxY + gap : b.minY - gap - h
        x = min(max(x, v.minX + 8), v.maxX - w - 8)
        y = min(max(y, v.minY + 8), v.maxY - h - 8)
        return NSRect(x: x, y: y, width: w, height: h)
    }

    private func placeLawn() { if lawn.panel.isVisible { lawn.panel.setFrame(lawnFrame(), display: true) } }

    // MARK: open / close

    private func showLawn() { lawn.show(at: lawnFrame(), animate: !model.reduceMotion) }
    private func hideLawn() { model.pinned = false; lawn.hide(animate: !model.reduceMotion) }

    private func togglePinned() {
        if lawn.isShown && model.pinned { hideLawn() } else { model.pinned = true; showLawn() }
    }

    /// From the menu bar: open the window and keep it open.
    func showPinned() { model.pinned = true; showLawn() }

    private func track() {
        if dragging || forced == "open" { return }
        let p = NSEvent.mouseLocation
        let overButton = button.frame.insetBy(dx: 8, dy: 8).contains(p)
        let overLawn = lawn.panel.isVisible && lawn.panel.frame.insetBy(dx: -6, dy: -6).contains(p)

        if overButton {
            if hoverSince == nil { hoverSince = Date() }
            if !lawn.isShown, Date().timeIntervalSince(hoverSince!) > 0.15 { showLawn() }
        } else { hoverSince = nil }

        // Hover-opened windows close shortly after the pointer leaves. A pinned window, or one you've clicked into
        // (it has keyboard focus, maybe you're typing), stays until you click the button or click elsewhere.
        if lawn.isShown && !model.pinned && !lawn.panel.isKeyWindow && !overButton && !overLawn {
            if leftSince == nil { leftSince = Date() }
            if Date().timeIntervalSince(leftSince!) > 0.4 { leftSince = nil; hideLawn() }
        } else { leftSince = nil }
    }
}
