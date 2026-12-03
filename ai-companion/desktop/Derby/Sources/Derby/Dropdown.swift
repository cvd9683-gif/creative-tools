import AppKit
import SwiftUI

/// What the horse button opens on click: the lanes themselves (handoff 6.3c). Each chat is a strip of turf with its
/// horse placed by state (gate, running, at the lit bulb), its name, where it lives and what it's doing.
/// Hover = a quick look (the lane brightens, the full step shows, ↗ and ✕ fade in). Click = the lane opens in place
/// (checklist, last prompt, Open / Handoff / End), one at a time. A lane that needs permission opens by itself.
@MainActor
final class DropdownModel: ObservableObject {
    @Published var expanded: String?
    @Published var hovered: String?
    /// End or Handoff: the receipt or handoff editor shows as a sheet in this same window.
    @Published var sheet: WebSheet.Kind?
    let web = WebSheet()
    let launcher: LauncherModel
    var onEnd: ((Lane) -> Void)?
    var onOpen: ((Lane) -> Void)?
    var onHandoff: ((Lane) -> Void)?
    var onAnswer: ((Lane, String) -> Void)?   // "allow" | "deny" | "terminal"
    var onAssign: ((Lane, String?, String?) -> Void)?   // project id, or a new project's name
    init(launcher: LauncherModel) { self.launcher = launcher }
}

/// Dark theme lawn colours from design/tokens.css.
enum Turf {
    static let ground = Color(hex: 0x1F4A20)
    static let stripe = Color(hex: 0x265627)
    static let lip = Color(hex: 0x3F8A3A)
    static let riser = Color(hex: 0x10300F)
}

struct DropdownView: View {
    @ObservedObject var model: DropdownModel
    @ObservedObject var launcher: LauncherModel
    @ObservedObject var web: WebSheet
    static let width: CGFloat = 380
    static let sheetWidth: CGFloat = 460
    static func width(for m: DropdownModel) -> CGFloat { m.sheet == nil ? width : sheetWidth }

    /// heightAt builds a second copy to measure; it must not take the one web view away from the real window.
    var measuring = false

    init(model: DropdownModel, measuring: Bool = false) {
        self.model = model; self.launcher = model.launcher; self.web = model.web; self.measuring = measuring
    }

    var body: some View {
        let rows = launcher.rows
        VStack(alignment: .leading, spacing: 0) {
            if model.sheet != nil {
                Button { model.sheet = nil } label: {
                    HStack(spacing: 5) { Image(systemName: "chevron.left").font(.system(size: 11, weight: .semibold)); Text("Lanes") }
                }
                .buttonStyle(FirstRunView.Quiet()).padding(.horizontal, 8).padding(.top, 6)
                .accessibilityLabel("Back to the lanes")
                if measuring { Color.clear.frame(height: min(web.height, 620)) }
                else { WebSheetView(sheet: web).frame(height: min(web.height, 620)) }
            } else if rows.isEmpty {
                Text("Send a message in a Claude, ChatGPT or Grok chat to start a lane")
                    .font(Fonts.label(13)).foregroundStyle(Palette.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(14)
            } else {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(rows) { lane in LaneView(lane: lane, model: model, reduceMotion: launcher.reduceMotion) }
                    }
                    .padding(8)
                    .animation(launcher.reduceMotion ? nil : .easeOut(duration: 0.2), value: model.expanded)
                }
                .scrollIndicators(.never)
                .frame(maxHeight: 520)
                .fixedSize(horizontal: false, vertical: true)
            }
            if model.sheet == nil && launcher.unreadable > 0 { Footer(unreadable: launcher.unreadable) }
        }
        .frame(width: Self.width(for: model))
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.black))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
    }
}

private struct LaneView: View {
    let lane: Lane
    @ObservedObject var model: DropdownModel
    let reduceMotion: Bool

    private var open: Bool { model.expanded == lane.id }
    private var away: Bool { model.launcher.isAway(lane) }
    private var peek: Bool { model.hovered == lane.id || open }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { model.expanded = open ? nil : lane.id } label: { head.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityLabel("\(Palette.serviceName(lane.service)), \(name), \(lane.place.spoken): \(status)")
                .accessibilityHint(open ? "Close this lane" : "Open this lane")
            if open { inside.transition(reduceMotion ? .identity : .opacity) }
        }
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(peek ? 0.07 : 0.03)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .strokeBorder(Palette.bulb, lineWidth: lane.needsPermission ? 1.5 : 0))
        .onHover { model.hovered = $0 ? lane.id : (model.hovered == lane.id ? nil : model.hovered) }
    }

    // MARK: the strip you see at a glance

    private var head: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(name).font(Fonts.label(13, .bold)).foregroundStyle(Palette.ink)
                    .lineLimit(1).truncationMode(.tail).layoutPriority(1)
                Spacer(minLength: 4)
                HStack(spacing: 2) {
                    IconButton(symbol: "arrow.up.right", name: "Go to \(name)") { model.onOpen?(lane) }
                    IconButton(symbol: "xmark", name: "End \(name) and print its receipt") { model.onEnd?(lane) }
                }
                .opacity(peek ? 1 : 0)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: peek)
                .accessibilityHidden(!peek)
            }
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Image(systemName: lane.place.symbol).font(.system(size: 10)).foregroundStyle(Palette.inkMuted)
                // hover shows the whole step; at rest it stays on one line
                Text(status).font(Fonts.label(12)).foregroundStyle(statusColor)
                    .lineLimit(peek ? nil : 1).fixedSize(horizontal: false, vertical: peek)
            }
            Track(lane: lane, away: away, bright: peek, reduceMotion: reduceMotion).frame(height: 34)
        }
        .padding(.horizontal, 10).padding(.top, 8).padding(.bottom, 10)
    }

    // MARK: opened in place

    private var inside: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let p = lane.permission {
                PermissionBar(permission: p,
                              allow: { model.onAnswer?(lane, "allow") },
                              deny: { model.onAnswer?(lane, "deny") },
                              terminal: { model.onAnswer?(lane, "terminal"); model.onOpen?(lane) })
            }
            if away {
                Text("The Claude app stops updating when its window is on another desktop. Bring it here, or open the chat in your browser so Derby can follow it.")
                    .font(Fonts.label(12)).foregroundStyle(Palette.inkMuted).fixedSize(horizontal: false, vertical: true)
            }
            if let todos = lane.todos, !todos.isEmpty { TodoList(todos: todos) }
            ProjectLine(lane: lane, projects: model.launcher.hub.projects,
                        assign: { id, name in model.onAssign?(lane, id, name) })
            if let prompt = lane.lastPrompt, !prompt.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    Text("You asked").font(Fonts.label(11, .bold)).foregroundStyle(Palette.inkMuted)
                    Text(prompt).font(Fonts.label(12)).foregroundStyle(Palette.ink)
                        .lineLimit(3).truncationMode(.tail).fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(spacing: 6) {
                if lane.isYourTurn && !lane.needsPermission { Button("Open") { model.onOpen?(lane) }.buttonStyle(FirstRunView.Primary()) }
                else { Button("Open") { model.onOpen?(lane) }.buttonStyle(Outline()) }
                Button("Handoff") { model.onHandoff?(lane) }.buttonStyle(Outline())
                Button("End") { model.onEnd?(lane) }.buttonStyle(FirstRunView.Quiet())
            }
        }
        .padding(.horizontal, 10).padding(.bottom, 12)
    }

    /// The hub names Claude Code chats "folder · Terminal"; the icon already says Terminal.
    private var name: String {
        lane.place == .terminal && lane.label.hasSuffix(" · Terminal") ? String(lane.label.dropLast(" · Terminal".count)) : lane.label
    }
    private var status: String {
        if away { return "Can't see this chat right now" }
        if lane.needsPermission { return "Needs permission" }
        if lane.isYourTurn { return "Your turn" }
        if lane.isWorking { return lane.currentStep ?? "Working" }
        return "Waiting for your next prompt"
    }
    private var statusColor: Color { !away && (lane.isYourTurn || lane.needsPermission) ? Palette.bulb : Palette.inkMuted }
}

/// The turf strip: gate on the left, finish line and bulb on the right, the horse placed by state.
/// Position means time, never progress: while working it creeps right the longer the reply runs and never
/// reaches the finish on its own (design/components.md, Horse).
private struct Track: View {
    let lane: Lane
    var away = false
    let bright: Bool
    let reduceMotion: Bool

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { tl in
            GeometryReader { g in
                let w = g.size.width, horseW: CGFloat = 40, finish = w - 22
                let gate: CGFloat = 6, arrived = finish - horseW + 4
                let x: CGFloat = {
                    if away { return gate }   // no state we can trust: the horse waits at the gate
                    if lane.isYourTurn || lane.needsPermission { return arrived }
                    guard lane.isWorking else { return gate }
                    let s = lane.replyStartedAt.map { max(0, tl.date.timeIntervalSince1970 - $0 / 1000) } ?? 0
                    return gate + 0.82 * (arrived - gate) * CGFloat(1 - exp(-s / 50))
                }()
                ZStack(alignment: .topLeading) {
                    // tread with faint stripes, lip on top, riser below
                    Rectangle().fill(Turf.ground)
                    HStack(spacing: 14) { ForEach(0..<Int(w / 28) + 1, id: \.self) { _ in Rectangle().fill(Turf.stripe).frame(width: 14) } }
                        .frame(width: w, alignment: .leading).clipped()
                    Rectangle().fill(bright ? Color.white.opacity(0.85) : Turf.lip).frame(height: 2)
                    Rectangle().fill(Turf.riser).frame(height: 4).offset(y: g.size.height - 4)
                    // finish line and bulb
                    Rectangle().fill(Color.white.opacity(0.7)).frame(width: 2, height: g.size.height - 6).offset(x: finish, y: 2)
                    BulbView(lit: !away && (lane.isYourTurn || lane.needsPermission)).frame(width: 9, height: 9).offset(x: finish + 6, y: 5)
                    HorseView(silk: Palette.silk(lane.service), galloping: lane.isWorking && !away, reduceMotion: reduceMotion)
                        .frame(width: horseW, height: 27)
                        .opacity(away ? 0.45 : 1)
                        .offset(x: x, y: g.size.height - 4 - 27 + 2)
                        .animation(reduceMotion ? nil : .linear(duration: 1), value: x)
                }
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
        }
        .accessibilityHidden(true)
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
                        .font(Fonts.label(12)).foregroundStyle(Palette.ink)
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
                Text("Which project?").font(Fonts.label(12)).foregroundStyle(Palette.inkMuted).underline()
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

/// Allow / Deny / Open in Terminal for a Claude Code permission prompt. Mac only; if nobody answers here, Claude Code
/// falls back to its own prompt in Terminal.
private struct PermissionBar: View {
    let permission: Lane.Permission
    let allow: () -> Void, deny: () -> Void, terminal: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let d = permission.detail ?? permission.tool {
                Text(d).font(.system(size: 11, design: .monospaced)).foregroundStyle(Palette.ink)
                    .lineLimit(3).truncationMode(.middle).fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 6) {
                Button("Allow", action: allow).buttonStyle(FirstRunView.Primary())
                Button("Deny", action: deny).buttonStyle(Outline())
                Button("Open in Terminal", action: terminal).buttonStyle(FirstRunView.Quiet())
            }
        }
    }
}

private struct Outline: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(Fonts.label(13, .bold)).foregroundStyle(Palette.ink)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Palette.ink.opacity(c.isPressed ? 0.4 : 0.6), lineWidth: 1))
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
                        .font(.system(size: 11)).foregroundStyle(done ? Palette.ink : Palette.inkMuted)
                    Text(t.content).font(Fonts.label(12, now ? .bold : .regular))
                        .foregroundStyle(done ? Palette.inkMuted : Palette.ink)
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
            Image(systemName: symbol).font(.system(size: 11, weight: .semibold)).foregroundStyle(Palette.inkMuted)
                .frame(width: 22, height: 22).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
    }
}

private struct Footer: View {
    let unreadable: Int
    var body: some View {
        Text("Can't read \(unreadable) \(unreadable == 1 ? "chat" : "chats") right now, so Derby isn't guessing")
            .font(Fonts.label(12)).foregroundStyle(Palette.inkMuted)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16).padding(.bottom, 12).padding(.top, 2)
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
