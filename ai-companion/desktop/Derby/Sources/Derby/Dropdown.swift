import AppKit
import Combine
import SwiftUI

/// What the pill opens on click: the lanes themselves (handoff 6.3c), in the carnival look as one stepped lawn
/// (Cathy, Dec 4). Hover = a quick look (the row brightens, the placard shows the full name and step, ↗ and ✕
/// appear). Click = the row's card opens in place (checklist, last prompt, Open / Handoff / End), one at a time.
/// A row that needs permission opens by itself.
@MainActor
final class DropdownModel: ObservableObject {
    @Published var expanded: String?
    @Published var hovered: String?
    /// Handoff (a row's, or the receipt's Make a handoff): the handoff editor shows as a sheet in this same window.
    /// `sheet` is what was asked for; `shownSheet` is what's on screen. The swap waits for the new page to draw, so
    /// the list (or receipt) stays put meanwhile instead of blinking to an empty "< Lanes" frame (Dec 4).
    @Published var sheet: WebSheet.Kind?
    @Published private(set) var shownSheet: WebSheet.Kind?
    /// Separate web views: the receipt stays loaded under the rows while a handoff opens and closes.
    let receiptWeb = WebSheet(), handoffWeb = WebSheet()
    private var bag: [AnyCancellable] = []
    let launcher: LauncherModel
    var onEnd: ((Lane) -> Void)?
    var onOpen: ((Lane) -> Void)?
    var onHandoff: ((Lane) -> Void)?
    var onPrint: (() -> Void)?
    var onClearReady: (() -> Void)?
    var onAnswer: ((Lane, String) -> Void)?   // "allow" | "deny" | "terminal"
    var onAssign: ((Lane, String?, String?) -> Void)?   // project id, or a new project's name
    init(launcher: LauncherModel) {
        self.launcher = launcher
        $sheet.sink { [weak self] k in
            guard let self else { return }
            if let k { self.handoffWeb.show(k) } else { self.handoffWeb.forget(); self.shownSheet = nil }
        }.store(in: &bag)
        handoffWeb.$ready.sink { [weak self] ready in
            guard let self, ready, let k = self.sheet, self.handoffWeb.shown == k else { return }
            self.shownSheet = k
        }.store(in: &bag)
    }
}

/// Carnival look (Cathy, Dec 4): light tokens from design/tokens.css. Paper, ink, awning red, turf.
/// Always dark, to match the hub window ([data-theme="dark"] in design/tokens.css, Cathy Dec 4).
enum Carn {
    static let paper = Color(hex: 0x14170F), raised = Color(hex: 0x1E2217), sunk = Color(hex: 0x0C0E08)
    static let ink = Color(hex: 0xF3EBD8), muted = Color(hex: 0xB9B199)
    static let line = Color(hex: 0x7F846A)        // outlines (--line)
    static let shadow = Color.black               // hard press shadows (--shadow-press)
    static let red = Color(hex: 0xFF5A4E), white = Color(hex: 0xEDE6D6)    // the awning
    static let redInk = Color(hex: 0xFF8A7F), onRed = Color(hex: 0x1B1A17) // main buttons
    static let bulb = Color(hex: 0xF5C400), onBulb = Color(hex: 0x1B1A17), bulbTint = Color(hex: 0x3B300C)
    static let turf = Color(hex: 0x1F4A20), stripe = Color(hex: 0x265627), rail = Color(hex: 0x123012)
    static let lip = Color(hex: 0x3F8A3A), riser = Color(hex: 0x10300F)
    static let sky = Color(hex: 0x121A1C), hill = Color(hex: 0x1F3B24)
    /// Silks on dark surfaces: design/IDENTITY.md, with Grok light (Palette.silk).
    static func silk(_ service: String) -> Color { Palette.silk(service) }
    /// Text on a silk (--on-silk-*): light on Claude and ChatGPT, ink on the light ones.
    static func onSilk(_ service: String) -> Color { ["claude", "chatgpt"].contains(service) ? Color(hex: 0xFBF6EA) : Color(hex: 0x24201A) }
}

/// The red and white awning across the top of every carnival panel.
struct Awning: View {
    var body: some View {
        Canvas { ctx, size in
            var x: CGFloat = 0, i = 0
            while x < size.width {
                ctx.fill(Path(CGRect(x: x, y: 0, width: 16, height: size.height)), with: .color(i % 2 == 0 ? Carn.red : Carn.white))
                x += 16; i += 1
            }
            ctx.fill(Path(CGRect(x: 0, y: size.height - 2, width: size.width, height: 2)), with: .color(Carn.shadow))
        }
        .frame(height: 14)
        .accessibilityHidden(true)
    }
}

struct DropdownView: View {
    @ObservedObject var model: DropdownModel
    @ObservedObject var launcher: LauncherModel
    @ObservedObject var receiptWeb: WebSheet
    @ObservedObject var handoffWeb: WebSheet
    static let width: CGFloat = 380
    static let sheetWidth: CGFloat = 460
    static func width(for m: DropdownModel) -> CGFloat { m.shownSheet == nil ? width : sheetWidth }

    /// heightAt builds a second copy to measure; it must not take the one web view away from the real window.
    var measuring = false

    init(model: DropdownModel, measuring: Bool = false) {
        self.model = model; self.launcher = model.launcher; self.receiptWeb = model.receiptWeb; self.handoffWeb = model.handoffWeb; self.measuring = measuring
    }

    var body: some View {
        let rows = launcher.rows
        VStack(alignment: .leading, spacing: 0) {
            Awning()
            if model.shownSheet == nil {
                RelaunchBar(relaunch: launcher.relaunch)
                if !launcher.ready.isEmpty { ReadyNote(names: launcher.ready, print: { model.onPrint?() }, clear: { model.onClearReady?() }) }
            }
            let receipt = model.shownSheet == nil && launcher.hub.receiptOpen && receiptWeb.ready
            if model.shownSheet != nil {
                Button { model.sheet = nil } label: {
                    HStack(spacing: 5) { Image(systemName: "chevron.left").font(.system(size: 11, weight: .bold)); Text("Lanes") }
                }
                .buttonStyle(CarnQuiet()).padding(.horizontal, 8).padding(.vertical, 4)
                .accessibilityLabel("Back to the lanes")
                if measuring { Color.clear.frame(height: min(handoffWeb.height, 620)) }
                else { WebSheetView(sheet: handoffWeb).frame(height: min(handoffWeb.height, 620)) }
            } else if rows.isEmpty {
                LawnView(rows: [], model: model, reduceMotion: launcher.reduceMotion)
                Text("Send a message in a Claude, ChatGPT or Grok chat to start a lane")
                    .font(Fonts.label(13, .bold)).foregroundStyle(Carn.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(14)
            } else {
                ScrollView {
                    LawnView(rows: rows, model: model, reduceMotion: launcher.reduceMotion)
                        .animation(launcher.reduceMotion ? nil : .easeOut(duration: 0.2), value: model.expanded)
                }
                .scrollIndicators(.never)
                .frame(maxHeight: receipt ? 230 : 540)   // the lawn stays in view above a printing receipt
                .fixedSize(horizontal: false, vertical: true)
            }
            // The receipt prints at the bottom of the main list, out of a slot under the rows, like a ticket from a
            // machine (the web's print animation). Only Done takes it away; the next one prints in the same spot.
            if receipt {
                ReceiptSlot()
                if measuring { Color.clear.frame(height: min(receiptWeb.height, 620)) }
                else { WebSheetView(sheet: receiptWeb).frame(height: min(receiptWeb.height, 620)) }
            }
            if model.shownSheet == nil && launcher.unreadable > 0 { Footer(unreadable: launcher.unreadable) }
        }
        .frame(width: Self.width(for: model))
        .background(alignment: .bottomLeading) { if !measuring { loading } }
        .background(Carn.paper)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Carn.line, lineWidth: 2))
    }
}

extension DropdownView {
    /// A page that's still loading stays in the window, 1 pt tall and see-through, at the width it will show at.
    /// Outside a window WebKit counts a web view as hidden and suspends its page after a few seconds; on a busy Mac
    /// the page hadn't drawn by then, so it never sent its height and the receipt never showed (Cathy, Dec 4 8:07 PM:
    /// ✕ printed nothing; Derby's log has the page suspended at 8:08).
    @ViewBuilder var loading: some View {
        // the receipt's page, too, whenever it's loaded but not in its slot (between receipts, under a handoff), so
        // the next receipt draws at once
        let inSlot = model.shownSheet == nil && launcher.hub.receiptOpen && receiptWeb.ready
        if receiptWeb.shown != nil && !inSlot {
            WebSheetView(sheet: receiptWeb).frame(width: Self.width, height: 1).opacity(0.01).allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        if model.sheet != nil && model.shownSheet != model.sheet {
            WebSheetView(sheet: handoffWeb).frame(width: Self.sheetWidth, height: 1).opacity(0.01).allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// The machine's slot the receipt comes out of (web `.widget__slot`): a sunk band with a dark slit.
private struct ReceiptSlot: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            Carn.sunk
            UnevenRoundedRectangle(topLeadingRadius: 2, topTrailingRadius: 2).fill(Color(hex: 0x1B1A17))
                .frame(height: 4).padding(.horizontal, 20).padding(.bottom, 3)
        }
        .frame(height: 14)
        .overlay(alignment: .top) { Rectangle().fill(Carn.line).frame(height: 2) }
        .accessibilityHidden(true)
    }
}

/// One stepped lawn, like the original (design/components/derby.js, Lawn): rows step down toward you, back rows
/// are narrower, and each horse stands on its own row and overlaps the row behind. A row opens in place: its card
/// drops in under it and the rows in front slide down.
private struct LawnView: View {
    let rows: [Lane]
    @ObservedObject var model: DropdownModel
    let reduceMotion: Bool
    static let band: CGFloat = 26   // sky, hill and rail above the first row (the first horse stands into it)

    var body: some View {
        let n = rows.count
        VStack(spacing: 0) {
            HillBand(frontInset: Geo(index: 0, count: max(n, 1)).inset).frame(height: Self.band)
            if rows.isEmpty {
                RowGround(geo: Geo(index: 0, count: 1)).frame(height: Geo(index: 0, count: 1).height)
            }
            ForEach(Array(rows.enumerated()), id: \.element.id) { i, lane in
                let geo = Geo(index: i, count: n)
                // after an opened card, leave room for this row's horse, which stands up into the row behind
                if i > 0 && model.expanded == rows[i - 1].id { RowGround(geo: geo).frame(height: geo.horseH - geo.tread + 4) }
                LawnRow(lane: lane, number: i + 1, geo: geo, model: model, reduceMotion: reduceMotion)
                    .zIndex(Double(i))
                if model.expanded == lane.id {
                    LaneCard(lane: lane, model: model)
                        .padding(.horizontal, 10).padding(.vertical, 8)
                        .background(Carn.riser)
                        .transition(reduceMotion ? .identity : .opacity)
                        .zIndex(Double(n + 1))
                }
            }
            Carn.riser.frame(height: 6)
        }
    }
}

/// Row sizes: s runs 0.64 (back) → 1 (front), as in lawnGeometry.
private struct Geo {
    let index: Int, count: Int
    var s: CGFloat { count <= 1 ? 1 : 0.64 + 0.36 * CGFloat(index) / CGFloat(count - 1) }
    var inset: CGFloat { (1 - s) * 84 }
    var tread: CGFloat { (34 * s).rounded() }
    var riser: CGFloat { (9 * s).rounded() }
    var height: CGFloat { tread + riser }
    var horseW: CGFloat { 66 * s }
    var horseH: CGFloat { 44 * s }
}

/// Sky, a hill and the white rail.
private struct HillBand: View {
    let frontInset: CGFloat
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Carn.sky))
            var hill = Path()
            hill.move(to: CGPoint(x: 0, y: h * 0.62))
            hill.addCurve(to: CGPoint(x: w * 0.34, y: h * 0.55), control1: CGPoint(x: w * 0.1, y: h * 0.2), control2: CGPoint(x: w * 0.22, y: h * 0.35))
            hill.addCurve(to: CGPoint(x: w, y: h * 0.45), control1: CGPoint(x: w * 0.5, y: h * 0.75), control2: CGPoint(x: w * 0.7, y: h * 0.05))
            hill.addLine(to: CGPoint(x: w, y: h)); hill.addLine(to: CGPoint(x: 0, y: h)); hill.closeSubpath()
            ctx.fill(hill, with: .color(Carn.hill))
            let railY = h - 5
            ctx.stroke(Path { $0.move(to: CGPoint(x: 0, y: railY)); $0.addLine(to: CGPoint(x: w, y: railY)) }, with: .color(Carn.white), lineWidth: 1.5)
            var x: CGFloat = 10
            while x < w { ctx.stroke(Path { $0.move(to: CGPoint(x: x, y: railY - 4)); $0.addLine(to: CGPoint(x: x, y: railY)) }, with: .color(Carn.white), lineWidth: 1.2); x += 34 }
            // the first row's ground, from here down
            ctx.fill(Path(CGRect(x: 0, y: h - 2, width: w, height: 2)), with: .color(Carn.riser))
        }
        .accessibilityHidden(true)
    }
}

/// The banks either side of a row (they step in toward the back) and the riser under it.
private struct RowGround: View {
    let geo: Geo
    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Carn.riser))
            ctx.fill(Path(CGRect(x: 0, y: 0, width: geo.inset, height: size.height)), with: .color(Carn.hill.opacity(0.75)))
            ctx.fill(Path(CGRect(x: size.width - geo.inset, y: 0, width: geo.inset, height: size.height)), with: .color(Carn.hill.opacity(0.75)))
        }
        .accessibilityHidden(true)
    }
}

/// One chat as a row of the lawn: a numbered placard, the gate, the horse placed by state, the finish line, post and
/// bulb. Hover = a quick look (the row brightens, the placard shows the full name and what it's doing, ↗ and ✕
/// appear). Click = open its card in place.
private struct LawnRow: View {
    let lane: Lane
    let number: Int
    let geo: Geo
    @ObservedObject var model: DropdownModel
    let reduceMotion: Bool

    private var open: Bool { model.expanded == lane.id }
    private var away: Bool { model.launcher.isAway(lane) }
    private var peek: Bool { model.hovered == lane.id || open }
    private var turn: Bool { !away && (lane.isYourTurn || lane.needsPermission) }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { tl in
            GeometryReader { g in
                let w = g.size.width, x0 = geo.inset, x1 = w - geo.inset, tread = geo.tread
                let plX = x0 + 6, plW: CGFloat = 118
                let startX = plX + plW + 6, finishX = x1 - 30
                let arrived = finishX - geo.horseW + 8
                let x: CGFloat = {
                    if away { return startX }
                    if turn { return arrived }
                    guard lane.isWorking else { return startX }
                    let s = lane.replyStartedAt.map { max(0, tl.date.timeIntervalSince1970 - $0 / 1000) } ?? 0
                    return startX + 0.82 * (arrived - startX) * CGFloat(1 - exp(-s / 50))
                }()
                ZStack(alignment: .topLeading) {
                    RowGround(geo: geo)
                    // tread, its wavy lip, gate and finish
                    Canvas { ctx, size in
                        let tr = CGRect(x: x0, y: 0, width: x1 - x0, height: tread)
                        ctx.fill(Path(tr), with: .color(peek ? Carn.stripe : (lane.isUnreadable ? Carn.riser : Carn.turf)))
                        var lip = Path(); lip.move(to: CGPoint(x: x0, y: 2.5))
                        var lx = x0
                        while lx < x1 { let nx = min(lx + 14, x1); lip.addQuadCurve(to: CGPoint(x: nx, y: 2.5), control: CGPoint(x: (lx + nx) / 2, y: -0.8)); lx = nx }
                        ctx.stroke(lip, with: .color(peek ? Carn.white : Carn.lip), lineWidth: peek ? 3 : 2.4)
                        for gx in [startX - 2, startX + 2] {
                            ctx.stroke(Path { $0.move(to: CGPoint(x: gx, y: 6)); $0.addLine(to: CGPoint(x: gx, y: tread)) }, with: .color(Carn.rail), lineWidth: 1.6)
                        }
                        ctx.stroke(Path { $0.move(to: CGPoint(x: finishX, y: 3)); $0.addLine(to: CGPoint(x: finishX, y: tread)) }, with: .color(Carn.white), lineWidth: 2)
                        let pw = 5 * geo.s, ph = 18 * geo.s
                        let post = CGRect(x: finishX + 5, y: tread - ph, width: pw, height: ph)
                        ctx.fill(Path(post), with: .color(Carn.red)); ctx.stroke(Path(post), with: .color(Carn.shadow), lineWidth: 0.8)
                        let r = 4.4 * geo.s, bulb = CGRect(x: finishX + 5 + pw / 2 - r, y: tread - ph - 2 * r + 1, width: 2 * r, height: 2 * r)
                        if turn { ctx.fill(Path(ellipseIn: bulb.insetBy(dx: -3, dy: -3)), with: .color(Carn.bulb.opacity(0.35))) }
                        ctx.fill(Path(ellipseIn: bulb), with: .color(turn ? Carn.bulb : Carn.sunk))
                        ctx.stroke(Path(ellipseIn: bulb), with: .color(Carn.shadow), lineWidth: 1.1)
                    }
                    if away {
                        Text("can't see this chat right now").font(Fonts.label(11)).foregroundStyle(Carn.white)
                            .position(x: (startX + finishX) / 2 + 20, y: tread / 2 + 2)
                    } else if !lane.isUnreadable {
                        RiderView(service: lane.service, working: lane.isWorking,
                                  phase: Double((number * 137) % 400) / 1000, reduceMotion: reduceMotion,
                                  paused: !model.launcher.open)
                            .frame(width: geo.horseW, height: geo.horseH)
                            .offset(x: x, y: tread - geo.horseH + 3)
                            .animation(reduceMotion ? nil : .linear(duration: 1), value: x)
                    }
                    Placard(number: number, service: lane.service, text: peek ? "\(name) · \(status)" : name,
                            turn: turn, idle: !lane.isWorking && !turn, scale: geo.s, wide: peek, maxW: x1 - plX - 12)
                        .offset(x: plX, y: tread - 22 * max(geo.s, 0.8) - 3)
                    if peek {
                        HStack(spacing: 0) {
                            IconButton(symbol: "arrow.up.right", name: "Go to \(name)") { model.onOpen?(lane) }
                            IconButton(symbol: "xmark", name: "End \(name) and print its receipt") { model.onEnd?(lane) }
                        }
                        .background(Capsule().fill(Carn.raised))
                        .overlay(Capsule().strokeBorder(Carn.line, lineWidth: 1.5))
                        .offset(x: x1 - 52, y: -12)
                    }
                }
            }
        }
        .frame(height: geo.height)
        .contentShape(Rectangle())
        .onTapGesture { model.expanded = open ? nil : lane.id }
        .onHover { model.hovered = $0 ? lane.id : (model.hovered == lane.id ? nil : model.hovered) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(number), \(Palette.serviceName(lane.service)), \(name), \(lane.place.spoken): \(status)")
        .accessibilityHint(open ? "Close this lane" : "Open this lane")
        .accessibilityAddTraits(.isButton)
    }

    /// The hub names Claude Code chats "folder · Terminal"; the place is said elsewhere.
    private var name: String { laneName(lane) }
    private var status: String { laneStatus(lane, away: away) }
}

func laneName(_ lane: Lane) -> String {
    lane.place == .terminal && lane.label.hasSuffix(" · Terminal") ? String(lane.label.dropLast(" · Terminal".count)) : lane.label
}
func laneStatus(_ lane: Lane, away: Bool) -> String {
    if away { return "Can't see this chat right now" }
    if lane.needsPermission { return "Needs permission" }
    if lane.isYourTurn { return "Your turn" }
    if lane.isWorking { return lane.currentStep ?? "Working" }
    return "Waiting for your next prompt"
}

/// The number in the chat's silk and its name, on a paper sign at the left of the row. Yellow when it's your turn.
private struct Placard: View {
    let number: Int, service: String, text: String
    let turn: Bool, idle: Bool
    let scale: CGFloat
    let wide: Bool
    let maxW: CGFloat
    var body: some View {
        let k = max(scale, 0.8)
        HStack(spacing: 5 * k) {
            ZStack {
                Circle().fill(Carn.silk(service)).overlay(Circle().strokeBorder(Carn.line, lineWidth: 1))
                Text("\(number)").font(Fonts.wordmark(12 * k)).foregroundStyle(Carn.onSilk(service))
            }
            .frame(width: 15 * k, height: 15 * k)
            Text(text).font(Fonts.label(12.5 * k, idle ? .regular : .bold)).foregroundStyle(turn ? Carn.onBulb : Carn.ink)
                .lineLimit(1).truncationMode(.tail)
        }
        .padding(.leading, 3).padding(.trailing, 7)
        .frame(height: 20 * k)
        .frame(maxWidth: wide ? maxW : 118, alignment: .leading)
        .fixedSize(horizontal: wide, vertical: false)
        .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(turn ? Carn.bulb : Carn.raised))
        .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(Carn.line, lineWidth: 1.2))
        .frame(maxWidth: wide ? maxW : 118, alignment: .leading)
    }
}

/// A row opened in place: what it's doing, a permission prompt, the to-do list, the project, the last prompt,
/// and Open / End (Make a handoff is on the receipt, Dec 6).
private struct LaneCard: View {
    let lane: Lane
    @ObservedObject var model: DropdownModel
    private var away: Bool { model.launcher.isAway(lane) }
    private var turn: Bool { !away && (lane.isYourTurn || lane.needsPermission) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(laneName(lane).uppercased()).font(Fonts.wordmark(20)).foregroundStyle(Carn.ink)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    Image(systemName: lane.place.symbol).font(.system(size: 10)).foregroundStyle(Carn.muted)
                    Text(Palette.serviceName(lane.service) + " ·").font(Fonts.label(12)).foregroundStyle(Carn.muted)
                    if turn {
                        Text(laneStatus(lane, away: away).uppercased()).font(Fonts.label(11, .bold)).foregroundStyle(Carn.onBulb)
                            .padding(.horizontal, 6).padding(.vertical, 1)
                            .background(RoundedRectangle(cornerRadius: 5).fill(Carn.bulb))
                            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Carn.line, lineWidth: 1.5))
                    } else {
                        Text(laneStatus(lane, away: away)).font(Fonts.label(12)).foregroundStyle(Carn.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if let p = lane.permission {
                PermissionBar(permission: p,
                              answer: { model.onAnswer?(lane, $0) },
                              terminal: { model.onAnswer?(lane, "terminal"); model.onOpen?(lane) })
            }
            if away {
                Text("The app stops updating when its window is on another desktop. Bring it here, or open the chat in your browser so Derby can follow it.")
                    .font(Fonts.label(12)).foregroundStyle(Carn.muted).fixedSize(horizontal: false, vertical: true)
            }
            if let todos = lane.todos, !todos.isEmpty { TodoList(todos: todos) }
            // Dec 6 (Cathy: handoff in the card was overwhelming): the project line only while the chat is new and
            // nothing waits on you. Make a handoff lives on the receipt.
            if !lane.needsPermission && (lane.turns ?? []).count <= 1 {
                ProjectLine(lane: lane, projects: model.launcher.hub.projects,
                            assign: { id, name in model.onAssign?(lane, id, name) })
            }
            // While Derby asks you something, the card is just the question (Dec 6: "too long"). ↗ on the row still opens it.
            if !lane.needsPermission, let prompt = lane.lastPrompt, !prompt.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    Text("You asked").font(Fonts.label(11, .bold)).foregroundStyle(Carn.muted)
                    Text(prompt).font(Fonts.label(12)).foregroundStyle(Carn.ink)
                        .lineLimit(3).truncationMode(.tail).fixedSize(horizontal: false, vertical: true)
                }
            }
            if !lane.needsPermission { HStack(spacing: 8) {
                // one primary button: Open, when it's your turn and no permission prompt is waiting
                if lane.isYourTurn && !lane.needsPermission { Button("Open") { model.onOpen?(lane) }.buttonStyle(CarnPrimary()) }
                else { Button("Open") { model.onOpen?(lane) }.buttonStyle(Outline()) }
                Button("End") { model.onEnd?(lane) }.buttonStyle(CarnQuiet())
            } }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(turn ? Carn.bulbTint : Carn.raised))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Carn.line, lineWidth: 2))
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Carn.shadow).offset(y: 2))
    }
}

/// Projects (handoff 6.5a): "Last time in <project> · Next step: …" with Copy last handoff, or, for a chat
/// in no project yet, one quiet "Which project?" menu.
private struct ProjectLine: View {
    let lane: Lane
    let projects: [HubState.ProjectRef]
    let assign: (String?, String?) -> Void
    @State private var copied = false

    var body: some View {
        if let p = lane.project {
            if let last = p.last {
                VStack(alignment: .leading, spacing: 6) {
                    (Text("Last time in \(p.name)").bold() + Text(last.fields?.nextStep.map { " · Next step: \($0)" } ?? ""))
                        .font(Fonts.label(12)).foregroundStyle(Carn.ink)
                        .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                    if let md = last.markdown, !md.isEmpty {
                        Button(copied ? "Copied" : "Copy last handoff") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(md, forType: .string)
                            copied = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copied = false }
                        }
                        .buttonStyle(Outline())
                    }
                }
            }
        } else {
            Menu {
                ForEach(projects) { p in Button(p.name) { assign(p.id, nil) } }
                if !projects.isEmpty { Divider() }
                Button("New project…") { if let name = askName() { assign(nil, name) } }
            } label: {
                Text("Which project?").font(Fonts.label(12)).foregroundStyle(Carn.muted).underline()
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel("Which project is this chat in?")
        }
    }

    /// A small "New project" box. Derby comes to the front for it so you can type.
    private func askName() -> String? {
        let alert = NSAlert()
        alert.messageText = "New project"
        alert.informativeText = "Handoffs from this chat will be saved to it."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        field.placeholderString = "Project name"
        alert.accessoryView = field
        alert.addButton(withTitle: "Add")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        let name = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }
}

/// A Claude Code permission prompt: what Claude wants (plain English), the exact command in a code box, then
/// Allow · Deny · More. More holds every other choice Terminal shows, in its order (always allow, all edits, auto mode)
/// and "Tell Claude what to do instead", which opens Terminal (Dec 6: every choice, but short and clean).
/// Mac only; if nobody answers here, Claude Code falls back to its prompt in Terminal.
private struct PermissionBar: View {
    let permission: Lane.Permission
    let answer: (String) -> Void, terminal: () -> Void
    private var more: [Lane.Permission.Choice] { (permission.choices ?? []).filter { $0.id != "allow" && $0.id != "deny" } }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let w = permission.what {
                Text(w).font(Fonts.label(13, .bold)).foregroundStyle(Carn.ink)
                    .lineLimit(3).fixedSize(horizontal: false, vertical: true)
            }
            if let d = permission.detail ?? permission.tool {
                Text(d).font(.system(size: 11, design: .monospaced)).foregroundStyle(Carn.ink)
                    .lineLimit(3).truncationMode(.middle).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 8).padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.black.opacity(0.22)))
            }
            HStack(spacing: 6) {
                Button("Allow") { answer("allow") }.buttonStyle(CarnPrimary())
                Button("Deny") { answer("deny") }.buttonStyle(Outline())
                Menu {
                    ForEach(more, id: \.self) { c in Button(c.label) { answer(c.id) } }
                    if !more.isEmpty { Divider() }
                    Button("Tell Claude what to do instead…", action: terminal)
                } label: {
                    HStack(spacing: 3) {
                        Text("More")
                        Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
                    }.font(Fonts.label(13, .bold)).foregroundStyle(Carn.muted)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .padding(.leading, 4)
                .accessibilityLabel("More choices")
            }
        }
    }
}

/// Carnival buttons (looks.html, carn): red with an ink edge and a hard shadow; paper for the rest.
struct CarnPrimary: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(Fonts.label(13, .bold)).foregroundStyle(Carn.onRed)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Carn.redInk))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Carn.line, lineWidth: 2))
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Carn.shadow).offset(y: c.isPressed ? 0 : 2))
            .offset(y: c.isPressed ? 2 : 0)
    }
}
struct Outline: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(Fonts.label(13, .bold)).foregroundStyle(Carn.ink)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Carn.raised))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Carn.line, lineWidth: 2))
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Carn.shadow).offset(y: c.isPressed ? 0 : 2))
            .offset(y: c.isPressed ? 2 : 0)
    }
}
struct CarnQuiet: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(Fonts.label(13, .bold)).foregroundStyle(Carn.muted.opacity(c.isPressed ? 0.7 : 1))
            .padding(.horizontal, 8).padding(.vertical, 6)
    }
}

/// Claude's to-do list: filled check for done, hollow circle for the rest. No count, no progress bar.
private struct TodoList: View {
    let todos: [Lane.Todo]
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(Array(todos.enumerated()), id: \.offset) { _, t in
                let done = t.status == "completed", now = t.status == "in_progress"
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    Image(systemName: done ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 11)).foregroundStyle(done ? Carn.ink : Carn.muted)
                    Text(t.content).font(Fonts.label(12, now ? .bold : .regular))
                        .foregroundStyle(done ? Carn.muted : Carn.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(t.content): \(done ? "done" : now ? "doing now" : "to do")")
            }
        }
    }
}

private struct IconButton: View {
    let symbol: String, name: String, action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 11, weight: .bold)).foregroundStyle(Carn.ink)
                .frame(width: 22, height: 22).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
    }
}

/// One note for every receipt that's ready (Cathy, Dec 4; web `readyNote`): chats you ended while a receipt showed,
/// and chats that closed on their own. Same names are counted, not repeated. Print shows them one after another and
/// ends nothing: running chats stay. End session lives only in the right-click menu.
private struct ReadyNote: View {
    let names: [String]
    let print: () -> Void
    /// Empties the list without printing (the chats stay ended, for handoffs).
    let clear: () -> Void

    static func list(_ names: [String]) -> String {
        var count: [String: Int] = [:], order: [String] = []
        for raw in names {
            let n = raw.replacingOccurrences(of: #" · (Terminal|Codex)$"#, with: "", options: .regularExpression)
            if count[n] == nil { order.append(n) }
            count[n, default: 0] += 1
        }
        return order.map { count[$0]! > 1 ? "\($0) (\(count[$0]!))" : $0 }.joined(separator: ", ")
    }

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(names.count == 1 ? "Receipt ready" : "\(names.count) receipts ready")
                    .font(Fonts.label(12, .bold)).foregroundStyle(Carn.ink)
                Text(Self.list(names))
                    .font(Fonts.label(12)).foregroundStyle(Carn.muted)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Button("Print", action: print).buttonStyle(Outline())
            Button("Clear", action: clear).buttonStyle(CarnQuiet())
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }
}

private struct Footer: View {
    let unreadable: Int
    var body: some View {
        Text("Can't read \(unreadable) \(unreadable == 1 ? "chat" : "chats") right now, so Derby isn't guessing")
            .font(Fonts.label(12)).foregroundStyle(Carn.muted)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 14).padding(.vertical, 10)
    }
}

/// Clicks land on the first try even though the panel never activates Derby; hover works without focus.
final class DropdownHost: NSHostingView<DropdownView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    /// A click inside the dropdown gives Derby the keyboard (for ⌘Q and Esc). The panel is non-activating,
    /// so the app you were in stays in front and gets the keyboard back when the dropdown closes.
    override func mouseDown(with e: NSEvent) {
        if window?.isKeyWindow == false { window?.makeKey() }
        super.mouseDown(with: e)
    }
}
