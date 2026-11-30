import AppKit
import Combine
import SwiftUI

/// Never becomes key or main, so the island can't take focus from what you're typing in.
final class IslandPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Where the island sits: around the notch, or just under the menu bar on Macs without one.
struct IslandGeometry: Equatable {
    var notch: CGSize = .zero     // width 0 = no notch
    var barHeight: CGFloat = 32   // compact height
    var hasNotch: Bool { notch.width > 0 }

    static func of(_ screen: NSScreen) -> IslandGeometry {
        var g = IslandGeometry()
        if screen.safeAreaInsets.top > 0, let l = screen.auxiliaryTopLeftArea, let r = screen.auxiliaryTopRightArea {
            g.notch = CGSize(width: screen.frame.width - l.width - r.width, height: screen.safeAreaInsets.top)
            g.barHeight = screen.safeAreaInsets.top
        }
        return g
    }
}

@MainActor
final class IslandModel: ObservableObject {
    @Published var geometry = IslandGeometry()
    @Published var expanded = false
    @Published var pulse = 0                     // bumps once per "your turn", drives the outward ring
    @Published var reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    @Published var webHeight: CGFloat = 220
    let hub: Hub
    let web = LawnWeb()

    static let wing: CGFloat = 118                // each side of the notch
    static let expandedWidth: CGFloat = 400
    static let maxWebHeight: CGFloat = 540

    init(hub: Hub) {
        self.hub = hub
        web.onHeight = { [weak self] h in self?.webHeight = h }
        hub.onConnect = { [weak self] in self?.web.reload() }
    }

    var lanes: [Lane] {
        // Your turn first, then working, then the rest; stable within each group.
        let rank: (Lane) -> Int = { $0.isYourTurn ? 0 : $0.isWorking ? 1 : $0.isUnreadable ? 3 : 2 }
        return hub.lanes.filter(\.isRow).enumerated().sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }.map(\.element)
    }
    var visible: Bool { !lanes.isEmpty }
    var gap: CGFloat { geometry.hasNotch ? geometry.notch.width : 8 }
    var compactSize: CGSize { CGSize(width: gap + 2 * Self.wing, height: geometry.barHeight) }
    var expandedSize: CGSize {
        CGSize(width: max(Self.expandedWidth, compactSize.width), height: geometry.barHeight + min(webHeight, Self.maxWebHeight) + 12)
    }
    var size: CGSize { !visible ? .zero : expanded ? expandedSize : compactSize }

    var spring: Animation { reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.38, dampingFraction: 0.8) }
}

/// Owns the panel: places it, tracks the pointer (the panel ignores clicks except while expanded, so the
/// menu bar under the wings keeps working), and rings the bell.
@MainActor
final class IslandController {
    static let panelSize = CGSize(width: 460, height: 640)
    let model: IslandModel
    let panel: IslandPanel
    private var timer: Timer?
    private var outsideSince: Date?
    private var bag: Set<AnyCancellable> = []

    init(hub: Hub, bell: Bell) {
        model = IslandModel(hub: hub)
        panel = IslandPanel(contentRect: NSRect(origin: .zero, size: Self.panelSize), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isFloatingPanel = true
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        let host = NSHostingView(rootView: IslandView(model: model))
        host.frame = NSRect(origin: .zero, size: Self.panelSize)
        panel.contentView = host

        hub.onFinish = { [weak self] lane in
            guard let self else { return }
            if !self.model.reduceMotion { self.model.pulse += 1 }
            if !hub.muted { bell.ring() }
            _ = lane
        }
        // Re-render when the hub's lanes change (the model reads them through computed properties).
        hub.objectWillChange.sink { [weak self] in self?.model.objectWillChange.send() }.store(in: &bag)

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.place() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.model.reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
        }
        place()
        panel.orderFrontRegardless()
        timer = Timer.scheduledTimer(withTimeInterval: 1 / 15, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.track() }
        }
    }

    private var screen: NSScreen { NSScreen.screens.first ?? NSScreen.main! }

    func place() {
        let s = screen
        model.geometry = IslandGeometry.of(s)
        let top = model.geometry.hasNotch ? s.frame.maxY : s.visibleFrame.maxY - 6
        panel.setFrame(NSRect(x: s.frame.midX - Self.panelSize.width / 2, y: top - Self.panelSize.height, width: Self.panelSize.width, height: Self.panelSize.height), display: true)
    }

    /// The island's rect on screen right now (top-centred in the panel).
    private func islandRect(_ size: CGSize) -> NSRect {
        let f = panel.frame
        return NSRect(x: f.midX - size.width / 2, y: f.maxY - size.height, width: size.width, height: size.height)
    }

    /// DERBY_FORCE=compact|expanded pins the state (screenshots, design review). Unset in normal use.
    private let forced = ProcessInfo.processInfo.environment["DERBY_FORCE"]

    private func track() {
        if let f = forced {
            let want = f == "expanded" && model.visible
            if model.expanded != want { model.expanded = want; panel.ignoresMouseEvents = !want }
            return
        }
        guard model.visible else {
            if model.expanded { model.expanded = false }
            panel.ignoresMouseEvents = true
            return
        }
        let p = NSEvent.mouseLocation
        if !model.expanded {
            if islandRect(model.compactSize).insetBy(dx: -2, dy: -2).contains(p) {
                withAnimation(model.spring) { model.expanded = true }
                panel.ignoresMouseEvents = false
            }
        } else if islandRect(model.expandedSize).insetBy(dx: -8, dy: -8).contains(p) {
            outsideSince = nil
        } else {
            if outsideSince == nil { outsideSince = Date() }
            if Date().timeIntervalSince(outsideSince!) > 0.3 {
                outsideSince = nil
                withAnimation(model.spring) { model.expanded = false }
                panel.ignoresMouseEvents = true
            }
        }
    }
}

// MARK: - Views

struct IslandView: View {
    @ObservedObject var model: IslandModel

    var body: some View {
        VStack(spacing: 0) {
            if model.visible {
                island
                    .frame(width: model.size.width, height: model.size.height, alignment: .top)
                    .background(shape.fill(.black))
                    .clipShape(shape)
                    .overlay(PulseRing(token: model.pulse, shape: shape))
                    .accessibilityElement(children: .contain)
            }
            Spacer(minLength: 0)
        }
        .frame(width: IslandController.panelSize.width, height: IslandController.panelSize.height, alignment: .top)
        .animation(model.spring, value: model.lanes.count)
    }

    /// Flat top flush with the screen edge (it grows out of the notch), continuous rounded bottom.
    /// Without a notch it's a full capsule.
    private var shape: some Shape {
        let r: CGFloat = model.expanded ? 26 : model.geometry.barHeight / 2
        let top: CGFloat = model.geometry.hasNotch ? 0 : r
        return UnevenRoundedRectangle(cornerRadii: .init(topLeading: top, bottomLeading: r, bottomTrailing: r, topTrailing: top), style: .continuous)
    }

    private var island: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                leftWing.frame(width: IslandModel.wing + (model.size.width - model.compactSize.width) / 2, alignment: .leading)
                Color.clear.frame(width: model.gap)
                rightWing.frame(width: IslandModel.wing + (model.size.width - model.compactSize.width) / 2, alignment: .trailing)
            }
            .frame(height: model.geometry.barHeight)
            .padding(.horizontal, 0)
            // Always in the view tree (kept loaded); only shown while expanded.
            LawnWebView(web: model.web)
                .frame(width: model.expandedSize.width - 12, height: min(model.webHeight, IslandModel.maxWebHeight))
                .opacity(model.expanded ? 1 : 0)
                .allowsHitTesting(model.expanded)
        }
    }

    @ViewBuilder private var leftWing: some View {
        if model.expanded {
            Color.clear
        } else {
            CompactHorses(lanes: model.lanes, reduceMotion: model.reduceMotion)
                .padding(.leading, 12)
        }
    }

    @ViewBuilder private var rightWing: some View {
        let lanes = model.lanes
        let turn = lanes.contains(where: \.isYourTurn)
        let running = lanes.filter(\.isWorking).count
        Group {
            if turn {
                Text("Your turn").foregroundStyle(Palette.bulb)
            } else if running > 0 {
                Text("\(running) running").foregroundStyle(Palette.ink)
            } else {
                Text("Idle").foregroundStyle(Palette.inkMuted)
            }
        }
        .font(Fonts.label(14, .bold))
        .lineLimit(1)
        .padding(.trailing, model.expanded ? 18 : 14)
        .accessibilityLabel(turn ? "Your turn" : running > 0 ? "\(running) chats running" : "No chats running")
    }
}

/// Left of the notch: one small horse per chat in its silk colour, galloping while that chat works.
/// A chat waiting on you stands at a lit bulb.
struct CompactHorses: View {
    let lanes: [Lane]
    let reduceMotion: Bool
    var body: some View {
        HStack(spacing: -5) {
            ForEach(lanes.prefix(3)) { l in
                HStack(spacing: 0) {
                    HorseView(silk: Palette.silk(l.service), galloping: l.isWorking, reduceMotion: reduceMotion)
                        .frame(width: 34, height: 23)
                    if l.isYourTurn { BulbView().frame(width: 8, height: 8).padding(.trailing, 6) }
                }
            }
            if lanes.count > 3 {
                Text("+\(lanes.count - 3)").font(Fonts.label(11, .bold)).foregroundStyle(Palette.inkMuted).padding(.leading, 9)
            }
        }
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
            .scaleEffect(1 + phase * 0.16)
            .opacity(Double(1 - phase) * 0.8)
            .allowsHitTesting(false)
            .onChange(of: token) {
                phase = 0
                withAnimation(.easeOut(duration: 0.9)) { phase = 1 }
            }
    }
}
