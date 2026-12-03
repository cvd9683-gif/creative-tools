import AppKit
import SwiftUI

/// What the horse button opens on click (handoff 6.3, Agent Huddle style in Derby's look): one row per chat with its
/// horse, name, where it lives and what it's doing, a jump-to arrow and ✕ (End). Clicking a row shows Claude's to-do
/// list. Calm: one idea per state, no counts, no progress bar, no time, no live output.
@MainActor
final class DropdownModel: ObservableObject {
    @Published var expanded: String?
    let launcher: LauncherModel
    var onEnd: ((Lane) -> Void)?
    var onOpen: ((Lane) -> Void)?
    var onFull: (() -> Void)?
    var onAnswer: ((Lane, String) -> Void)?   // "allow" | "deny"
    init(launcher: LauncherModel) { self.launcher = launcher }
}

struct DropdownView: View {
    @ObservedObject var model: DropdownModel
    @ObservedObject var launcher: LauncherModel
    static let width: CGFloat = 340

    init(model: DropdownModel) { self.model = model; self.launcher = model.launcher }

    var body: some View {
        let rows = launcher.rows
        VStack(alignment: .leading, spacing: 0) {
            if rows.isEmpty {
                Text("Send a message in a Claude, ChatGPT or Grok chat to start a lane")
                    .font(Fonts.label(13)).foregroundStyle(Palette.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 14).padding(.vertical, 14)
            } else {
                ScrollView {
                    VStack(spacing: 2) {
                        ForEach(rows) { lane in RowView(lane: lane, model: model, reduceMotion: launcher.reduceMotion) }
                    }
                    .padding(6)
                }
                .scrollIndicators(.never)
                .frame(maxHeight: 420)
                .fixedSize(horizontal: false, vertical: true)
            }
            Footer(unreadable: launcher.unreadable, onFull: { model.onFull?() })
        }
        .frame(width: Self.width)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.black))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
    }
}

private struct RowView: View {
    let lane: Lane
    @ObservedObject var model: DropdownModel
    let reduceMotion: Bool

    private var open: Bool { model.expanded == lane.id }
    private var todos: [Lane.Todo] { lane.todos ?? [] }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                // the row's main button: shows the to-do list when there is one
                Button { if !todos.isEmpty { model.expanded = open ? nil : lane.id } } label: {
                    HStack(spacing: 10) {
                        ZStack(alignment: .bottomTrailing) {
                            HorseView(silk: Palette.silk(lane.service), galloping: lane.isWorking, reduceMotion: reduceMotion)
                                .frame(width: 36, height: 24)
                            if lane.isYourTurn || lane.needsPermission {
                                BulbView().frame(width: 8, height: 8).offset(x: 2, y: 1)
                            }
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(name).font(Fonts.label(13, .bold)).foregroundStyle(Palette.ink)
                                .lineLimit(1).truncationMode(.tail)
                            HStack(spacing: 5) {
                                Image(systemName: lane.place.symbol).font(.system(size: 10)).foregroundStyle(Palette.inkMuted)
                                Text(status).font(Fonts.label(12)).foregroundStyle(statusColor).lineLimit(1)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(Palette.serviceName(lane.service)), \(lane.label), \(lane.place.spoken): \(status)")
                .accessibilityHint(todos.isEmpty ? "" : (open ? "Hide the to-do list" : "Show the to-do list"))

                IconButton(symbol: "arrow.up.right", name: "Go to \(lane.label)") { model.onOpen?(lane) }
                IconButton(symbol: "xmark", name: "End \(lane.label) and print its receipt") { model.onEnd?(lane) }
            }

            if let p = lane.permission {
                PermissionBar(permission: p,
                              allow: { model.onAnswer?(lane, "allow") },
                              deny: { model.onAnswer?(lane, "deny") },
                              terminal: { model.onOpen?(lane) })
            }
            if open && !todos.isEmpty { TodoList(todos: todos) }
        }
        .padding(.horizontal, 8).padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.white.opacity(open ? 0.06 : 0)))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
            .strokeBorder(Palette.bulb, lineWidth: lane.needsPermission ? 1.5 : 0))
    }

    /// The hub names Claude Code chats "folder · Terminal"; the icon already says Terminal.
    private var name: String {
        lane.place == .terminal && lane.label.hasSuffix(" · Terminal") ? String(lane.label.dropLast(" · Terminal".count)) : lane.label
    }

    private var status: String {
        if lane.needsPermission { return "Needs permission" }
        if lane.isYourTurn { return "Your turn" }
        if lane.isWorking { return lane.currentStep ?? "Working" }
        return "Waiting for your next prompt"
    }
    private var statusColor: Color { lane.isYourTurn || lane.needsPermission ? Palette.bulb : Palette.inkMuted }
}

/// Allow / Deny / Open in Terminal for a Claude Code permission prompt. Mac only; if nobody answers here, Claude Code
/// falls back to its own prompt in Terminal.
private struct PermissionBar: View {
    let permission: Lane.Permission
    let allow: () -> Void, deny: () -> Void, terminal: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let d = permission.detail ?? permission.tool {
                Text(d).font(.system(size: 11, design: .monospaced)).foregroundStyle(Palette.ink)
                    .lineLimit(2).truncationMode(.middle)
            }
            HStack(spacing: 6) {
                Button("Allow", action: allow).buttonStyle(FirstRunView.Primary())
                Button("Deny", action: deny).buttonStyle(Outline())
                Button("Open in Terminal", action: terminal).buttonStyle(FirstRunView.Quiet())
            }
        }
        .padding(.leading, 46)
    }
    struct Outline: ButtonStyle {
        func makeBody(configuration c: Configuration) -> some View {
            c.label.font(Fonts.label(13, .bold)).foregroundStyle(Palette.ink)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Palette.ink.opacity(c.isPressed ? 0.4 : 0.6), lineWidth: 1))
        }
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
        .padding(.leading, 46)
    }
}

private struct IconButton: View {
    let symbol: String, name: String, action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 11, weight: .semibold)).foregroundStyle(Palette.inkMuted)
                .frame(width: 24, height: 24).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
    }
}

private struct Footer: View {
    let unreadable: Int
    let onFull: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if unreadable > 0 {
                Text("Can't read \(unreadable) \(unreadable == 1 ? "chat" : "chats") right now, so Derby isn't guessing")
                    .font(Fonts.label(12)).foregroundStyle(Palette.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button("Open full Derby", action: onFull).buttonStyle(FirstRunView.Quiet()).padding(.leading, -8)
        }
        .padding(.horizontal, 14).padding(.bottom, 8).padding(.top, 2)
    }
}

/// Clicks land on the first try even though the panel never activates Derby.
final class DropdownHost: NSHostingView<DropdownView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
