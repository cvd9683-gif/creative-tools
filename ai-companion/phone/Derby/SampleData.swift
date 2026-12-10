import Foundation

// MADE-UP DATA. The gig-poster session from PRD §4 (same as extension/shared/demo.js), for screenshots only:
// launch with `-demo 1`. Nothing here comes from a real chat, and those screens show the "Made-up data" strip.

enum Service {
    case claude, claudeCode, chatgpt, grok, gemini, other
    var name: String {
        switch self {
        case .claude: return "Claude"
        case .claudeCode: return "Claude Code"
        case .chatgpt: return "ChatGPT"
        case .grok: return "Grok"
        case .gemini: return "Gemini"
        case .other: return "Chat"
        }
    }
    /// The riders' file prefix (design/riders/<prefix>-…png).
    var rider: String {
        switch self {
        case .claude, .claudeCode: return "claude"
        case .chatgpt: return "chatgpt"
        case .grok: return "grok"
        case .gemini: return "gemini"
        case .other: return "other"
        }
    }
}

enum TrackState {
    case idle, working, yourTurn, unreadable
    var word: String {
        switch self {
        case .idle: return "Idle"
        case .working: return "Working…"
        case .yourTurn: return "Your turn"
        case .unreadable: return "Can't read"
        }
    }
}

/// Where the chat lives on the Mac. Shown as an icon on the row, in words on the track page.
enum Place {
    case terminal, app, browser, cloud
    var symbol: String {
        switch self {
        case .terminal: return "terminal"
        case .app: return "macwindow"
        case .browser: return "globe"
        case .cloud: return "cloud"
        }
    }
    func spoken(_ s: Service) -> String {
        switch self {
        case .terminal: return "Terminal on your Mac"
        case .app: return "the \(s.name) app on your Mac"
        case .browser: return "a browser tab on your Mac"
        case .cloud: return "a cloud session, not on your Mac"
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
    let key: String       // the lane's id on the board
    var id: String { key }
    let number: Int       // lane number; lanes never reorder
    let service: Service
    let name: String
    let state: TrackState
    let place: Place
    var since: Date? = nil        // when a working chat started its reply: the horse's spot is by time, never progress
    var step: String? = nil
    var detail: String? = nil     // folder or tab, under "Where it lives"
    var checklistTitle: String? = nil
    var checklist: [ChecklistItem] = []
}

extension Track {
    /// A chat from the relay's board: name, service, state, place and reply start only.
    init(lane l: BoardLane, number: Int) {
        let place: Place = {
            switch l.surface {
            case "terminal": return .terminal
            case "app": return .app
            case "cloud": return .cloud
            default: return .browser
            }
        }()
        let service: Service = {
            switch l.service {
            case "claude": return place == .terminal || place == .cloud ? .claudeCode : .claude
            case "chatgpt": return .chatgpt
            case "grok": return .grok
            case "gemini": return .gemini
            default: return .other
            }
        }()
        let state: TrackState = l.state == "working" ? .working : l.state == "your_turn" ? .yourTurn : l.state == "unreadable" ? .unreadable : .idle
        self.init(key: l.id, number: number, service: service, name: l.name, state: state, place: place,
                  since: l.since.map { Date(timeIntervalSince1970: $0 / 1000) })
    }

    /// The line under the name: Claude Code's step when the sample has one, otherwise the state in words.
    var stepLine: String {
        if let step { return step }
        switch state {
        case .working: return "Working"
        case .yourTurn: return "Reply ready"
        case .idle: return "Waiting for your next prompt"
        case .unreadable: return "Derby can't read this chat right now"
        }
    }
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
        Track(key: "sample-1", number: 1, service: .claudeCode, name: "gig poster site", state: .working, place: .terminal,
              step: "Editing poster.css", detail: "~/gig-poster-site",
              checklistTitle: "Claude's checklist",
              checklist: [
                .init(text: "Set up the page with the poster size", status: .done),
                .init(text: "Add the two headlines", status: .done),
                .init(text: "Style the pink and orange inks", status: .now),
                .init(text: "Check the poster on a phone screen", status: .pending),
                .init(text: "Add the show date and venue", status: .pending),
              ]),
        Track(key: "sample-2", number: 2, service: .chatgpt, name: "color palette ideas", state: .yourTurn, place: .browser,
              step: "Reply ready", detail: "chatgpt.com tab",
              checklistTitle: "Steps in this reply",
              checklist: [
                .init(text: "Thinking", status: .done),
                .init(text: "Searching the web", status: .done),
                .init(text: "Writing the reply", status: .done),
              ]),
        Track(key: "sample-3", number: 3, service: .claude, name: "print checklist", state: .working, place: .app,
              step: "Searching the web", detail: nil,
              checklistTitle: "Steps in this reply",
              checklist: [
                .init(text: "Thinking", status: .done),
                .init(text: "Searching the web", status: .now),
                .init(text: "Writing the reply", status: .pending),
              ]),
        Track(key: "sample-4", number: 4, service: .claude, name: "set list blurb", state: .idle, place: .browser,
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
