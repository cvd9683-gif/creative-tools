import Foundation
import SwiftUI

/// One chat on the lawn, as the hub reports it (`/api/state`, `/api/events`). Fields Derby for Mac doesn't use are ignored.
struct Lane: Decodable, Identifiable, Equatable {
    let id: String
    let service: String
    let task: String?
    let state: String           // working | your_turn | idle | unreadable
    let surface: String?        // terminal | app | browser (nil = browser, from the extension)
    let key: String?
    let replyStartedAt: Double? // ms since 1970
    let chatUrl: String?
    let cwd: String?
    let tty: String?           // Claude Code's terminal, e.g. /dev/ttys003 (from the hook), for ↗
    let term: String?          // TERM_PROGRAM, e.g. Apple_Terminal
    let joined: Bool?          // false until you send a message in it this session (nil = saved before that rule)
    let sent: Int?
    let baseSent: Int?
    let turns: [Turn]?
    let lastPrompt: String?
    struct Turn: Decodable, Equatable {}
    /// What Claude is doing now, from the hooks ("Editing files", "Running a command"). The last one not done is current.
    let steps: [Step]?
    struct Step: Decodable, Equatable { let label: String; let done: Bool? }
    /// Claude's to-do list (TodoWrite in the hook payload). Hub side not built yet: see handoff 6.3 hub spec.
    let todos: [Todo]?
    struct Todo: Decodable, Equatable, Hashable { let content: String; let status: String; let activeForm: String? }
    /// A Claude Code permission prompt. `choices` are the ones Terminal shows, in its order, worded by the hub
    /// (allow, always, edits, auto, deny).
    let permission: Permission?
    struct Permission: Decodable, Equatable { let id: String; let tool: String?; let detail: String?; let what: String?; let choices: [Choice]?
        struct Choice: Decodable, Equatable, Hashable { let id: String; let label: String }
    }

    /// The project this chat belongs to (hub/projects.mjs), with its newest handoff. None: Derby asks.
    let project: Project?
    struct Project: Decodable, Equatable {
        let id: String
        let name: String
        let last: Handoff?
        struct Handoff: Decodable, Equatable {
            let markdown: String?
            let fields: Fields?
            struct Fields: Decodable, Equatable { let nextStep: String? }
        }
    }

    var currentStep: String? { (steps?.last(where: { $0.done != true }) ?? steps?.last)?.label }
    var needsPermission: Bool { permission != nil }

    var label: String { (task?.isEmpty == false ? task! : "Chat") }
    var isWorking: Bool { state == "working" }
    var isYourTurn: Bool { state == "your_turn" }
    var isUnreadable: Bool { state == "unreadable" }
    /// Counts on the button: you've used it this session and Derby can read it (same rule as model.js rowsOf).
    var isRow: Bool { (joined ?? ((sent ?? 0) > (baseSent ?? 0) || !(turns ?? []).isEmpty)) && !isUnreadable }
    var place: Place {
        switch surface {
        case "terminal": return .terminal
        case "app": return .app
        default: return .browser
        }
    }
    enum Place { case terminal, app, browser
        /// Where the chat lives, as an icon (lane labels get cut off, so no words).
        var symbol: String {
            switch self {
            case .terminal: return "terminal"
            case .app: return "macwindow"
            case .browser: return "globe"
            }
        }
        var spoken: String {
            switch self {
            case .terminal: return "in Terminal"
            case .app: return "in the desktop app"
            case .browser: return "in the browser"
            }
        }
    }
}

struct HubState: Decodable {
    struct Inner: Decodable {
        let lanes: [Lane]
        let muted: Bool?
        let held: [String]?      // chats that closed on their own (tab closed, Claude Code quit): receipt ready
        let waiting: [String]?   // chats you ended while another receipt showed: receipt ready
        let receipt: ReceiptRef? // the receipt open now (nil after Done)
        let ended: [String: EndedRef]?
    }
    struct ReceiptRef: Decodable { let laneId: String? }
    struct EndedRef: Decodable { let task: String? }
    let state: Inner
    let projects: [ProjectRef]?
    let settings: Settings?
    struct ProjectRef: Decodable, Equatable, Identifiable { let id: String; let name: String }
    struct Settings: Decodable, Equatable { let handoffIntoClaudeCode: Bool? }
}

/// Colours from design/tokens.css, dark theme (the button is always black).
enum Palette {
    static let bulb = Color(hex: 0xF5C400)
    static let ink = Color(hex: 0xF3EEE2)
    static let inkMuted = Color(hex: 0xB3AB99)
    static let track = Color.white.opacity(0.14)
    /// Silks on black surfaces (the pill). Same as design/IDENTITY.md, except Grok: its ink silk disappears on black.
    static func silk(_ service: String) -> Color { identitySilk(service) ?? Color(hex: 0xF3EEE2) }
    /// The identity silks (design/IDENTITY.md); nil for Grok, whose colour depends on the surface.
    static func identitySilk(_ service: String) -> Color? {
        switch service {
        case "claude": return Color(hex: 0xE2412D)
        case "chatgpt": return Color(hex: 0x3346B8)
        case "gemini": return Color(hex: 0xF5C400)
        case "grok": return nil
        default: return Color(hex: 0xEF7FB0)
        }
    }
    static func serviceName(_ service: String) -> String {
        switch service {
        case "claude": return "Claude"
        case "chatgpt": return "ChatGPT"
        case "gemini": return "Gemini"
        case "grok": return "Grok"
        default: return "Chat"
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

enum Fonts {
    /// Registers the design system's fonts from the app bundle (CoreText reads the .woff2 files directly).
    static func register() {
        let urls = Bundle.main.urls(forResourcesWithExtension: "woff2", subdirectory: "fonts") ?? []
        for u in urls { CTFontManagerRegisterFontsForURL(u as CFURL, .process, nil) }
    }
    static func wordmark(_ size: CGFloat) -> Font { .custom("BigShoulders-Bold", size: size) }
    static func label(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .custom("AtkinsonHyperlegibleNext-Regular", size: size).weight(weight)
    }
}
