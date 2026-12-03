import Foundation

// MADE-UP DATA. The gig-poster session from PRD §4 (same as extension/shared/demo.js).
// Nothing here comes from a real chat. The app shows a "Made-up data" strip on every screen.

enum Service {
    case claude, claudeCode, chatgpt, grok
    var name: String {
        switch self {
        case .claude: return "Claude"
        case .claudeCode: return "Claude Code"
        case .chatgpt: return "ChatGPT"
        case .grok: return "Grok"
        }
    }
}

enum TrackState {
    case idle, working, yourTurn
    var word: String {
        switch self {
        case .idle: return "Idle"
        case .working: return "Working…"
        case .yourTurn: return "Your turn"
        }
    }
}

/// Where the chat lives on the Mac. Shown as an icon on the row, in words on the track page.
enum Place {
    case terminal, app, browser
    var symbol: String {
        switch self {
        case .terminal: return "terminal"
        case .app: return "macwindow"
        case .browser: return "globe"
        }
    }
    func spoken(_ s: Service) -> String {
        switch self {
        case .terminal: return "Terminal on your Mac"
        case .app: return "the \(s.name) app on your Mac"
        case .browser: return "Arc on your Mac"
        }
    }
}

struct ChecklistItem: Identifiable {
    enum Status { case done, now, pending }
    let id = UUID()
    let text: String
    let status: Status
}

struct Track: Identifiable {
    let id: Int          // lane number; lanes never reorder
    let service: Service
    let name: String
    let state: TrackState
    let place: Place
    let step: String
    let detail: String?  // folder or tab, under "Where it lives"
    let checklistTitle: String
    let checklist: [ChecklistItem]
}

struct Receipt: Identifiable {
    let id = 1
    let service: Service
    let name: String
    let when: String
    let yourPrompts: Int
    let yourK: Double     // ≈ thousand tokens, from text length
    let repliesK: Double
    let sentence: String
    let cites: [Int]
    let quotes: [String]
    let couldBe: String
    let savingK: Double
    let why: String
}

enum Sample {
    static let tracks: [Track] = [
        Track(id: 1, service: .claudeCode, name: "gig poster site", state: .working, place: .terminal,
              step: "Editing poster.css", detail: "~/gig-poster-site",
              checklistTitle: "Claude's checklist",
              checklist: [
                .init(text: "Set up the page with the poster size", status: .done),
                .init(text: "Add the two headlines", status: .done),
                .init(text: "Style the pink and orange inks", status: .now),
                .init(text: "Check the poster on a phone screen", status: .pending),
                .init(text: "Add the show date and venue", status: .pending),
              ]),
        Track(id: 2, service: .chatgpt, name: "color palette ideas", state: .yourTurn, place: .browser,
              step: "Reply ready", detail: "chatgpt.com tab",
              checklistTitle: "Steps in this reply",
              checklist: [
                .init(text: "Thinking", status: .done),
                .init(text: "Searching the web", status: .done),
                .init(text: "Writing the reply", status: .done),
              ]),
        Track(id: 3, service: .claude, name: "print checklist", state: .working, place: .app,
              step: "Searching the web", detail: nil,
              checklistTitle: "Steps in this reply",
              checklist: [
                .init(text: "Thinking", status: .done),
                .init(text: "Searching the web", status: .now),
                .init(text: "Writing the reply", status: .pending),
              ]),
        Track(id: 4, service: .claude, name: "set list blurb", state: .idle, place: .browser,
              step: "Waiting for your next prompt", detail: "claude.ai tab",
              checklistTitle: "Steps in the last reply",
              checklist: [
                .init(text: "Thinking", status: .done),
                .init(text: "Writing the reply", status: .done),
              ]),
    ]

    static let receipt = Receipt(
        service: .claude, name: "headline copy", when: "Thu Dec 3 · 2:10 to 3:05 pm",
        yourPrompts: 9, yourK: 0.6, repliesK: 5.5,
        sentence: "Most of this chat was Claude's lists of headlines.",
        cites: [3, 5, 6],
        quotes: ["Shorter. All caps. Give me another set.",
                 "Another set please, less pun-y.",
                 "New headline options? Keep them all caps."],
        couldBe: "Gig poster for The Lantern Kids, Elsewhere, Fri Dec 12, for people who go to small indie shows. I liked LANTERNS UP and GLOW ON. Give me 3 more like those: all caps, 3 words or fewer, no puns.",
        savingK: 2.8,
        why: "One ask with who it's for and the two you liked, instead of three rounds of \u{201C}another set\u{201D}."
    )
}
