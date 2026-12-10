import Foundation
import SwiftUI

/// One chat on the board, as the relay sends it (relay/README.md). Names, service, state and place only: never chat text.
struct BoardLane: Decodable, Equatable {
    let id: String
    let name: String
    let service: String
    let state: String          // working | your_turn | idle | unreadable
    let surface: String?       // terminal | app | browser | cloud
    let since: Double?         // ms: when a working chat started its reply, for the horse's spot
}

private struct Board: Decodable { let lanes: [BoardLane]; let at: Double }
private struct Pairing: Decodable { let room: String; let phoneKey: String }

/// Talks to the Derby relay: pairs once with the code from the Mac, then long-polls the board while the app is open.
@MainActor
final class Relay: ObservableObject {
    enum Status: Equatable { case unpaired, connecting, live, offline(String) }
    @Published private(set) var status: Status
    @Published private(set) var lanes: [BoardLane] = []

    private var base: URL?, room: String?, key: String?
    private var loop: Task<Void, Never>?

    init() {
        base = Keychain.get("relay").flatMap(URL.init(string:))
        room = Keychain.get("room"); key = Keychain.get("phoneKey")
        status = (base != nil && room != nil && key != nil) ? .connecting : .unpaired
    }

    /// The relay on Render (relay/README.md). The field starts with it; a Wi-Fi address still works in Debug builds.
    static let onlineAddress = "https://derby-relay.onrender.com"
    var savedAddress: String { Keychain.get("relay") ?? Self.onlineAddress }

    /// POST /v1/pair {code} → {room, phoneKey}. Returns an error line to show, or nil when paired.
    func pair(address: String, code: String) async -> String? {
        var a = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if !a.contains("://") { a = "http://" + a }
        while a.hasSuffix("/") { a.removeLast() }
        guard let url = URL(string: a), url.host != nil else { return "That address doesn't look right" }
        var req = URLRequest(url: url.appendingPathComponent("v1/pair"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["code": code])
        req.timeoutInterval = 60   // Render's free relay sleeps when nobody visits; waking takes up to a minute
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            let codeHTTP = (resp as? HTTPURLResponse)?.statusCode ?? 0
            guard codeHTTP == 200, let p = try? JSONDecoder().decode(Pairing.self, from: data) else {
                if codeHTTP == 429 { return "Too many tries. Wait a few minutes and get a new code" }
                return "That code didn't work. Codes work once, for 10 minutes"
            }
            Keychain.set("relay", url.absoluteString); Keychain.set("room", p.room); Keychain.set("phoneKey", p.phoneKey)
            base = url; room = p.room; key = p.phoneKey
            status = .connecting
            start()
            return nil
        } catch {
            return "Can't reach \(url.host ?? a). Check the address, and that the phone is online. The relay may be waking up: try again in a minute"
        }
    }

    func unpair() {
        loop?.cancel(); loop = nil
        for k in ["room", "phoneKey"] { Keychain.remove(k) }
        room = nil; key = nil; lanes = []
        status = .unpaired
    }

    /// GET /v1/rooms/:room/board?since=&wait=25, in a loop while the app is open.
    func start() {
        guard loop == nil, let base, let room, let key else { return }
        loop = Task { [weak self] in
            var since: Double = 0
            while !Task.isCancelled {
                var c = URLComponents(url: base.appendingPathComponent("v1/rooms/\(room)/board"), resolvingAgainstBaseURL: false)!
                c.queryItems = [URLQueryItem(name: "since", value: String(Int(since))), URLQueryItem(name: "wait", value: "25")]
                var req = URLRequest(url: c.url!)
                req.setValue("Bearer \(key)", forHTTPHeaderField: "authorization")
                req.timeoutInterval = 35
                do {
                    let (data, resp) = try await URLSession.shared.data(for: req)
                    let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                    if code == 401 { self?.unpair(); return }       // unpaired on the Mac: pair again
                    guard code == 200, let b = try? JSONDecoder().decode(Board.self, from: data) else { throw URLError(.badServerResponse) }
                    since = b.at
                    if self?.lanes != b.lanes { self?.lanes = b.lanes }
                    self?.status = .live
                } catch {
                    if Task.isCancelled { return }
                    self?.status = .offline("Can't reach your Mac's relay")
                    try? await Task.sleep(for: .seconds(3))
                }
            }
        }
    }

    func stop() { loop?.cancel(); loop = nil }

    /// The board as tracks, numbered in board order (lanes never reorder).
    var tracks: [Track] { lanes.enumerated().map { Track(lane: $1, number: $0 + 1) } }
}
