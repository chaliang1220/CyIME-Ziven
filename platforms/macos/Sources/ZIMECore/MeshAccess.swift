import Foundation

/// Mutations are serialized on the main queue. A grant identifies one client
/// of this LAN server, independent of its IP address and of WebDAV membership.
public final class MeshAccess {
    public static let shared = MeshAccess()
    private let defaults: UserDefaults
    private struct State: Codable {
        var grants = [String: String]()
        var paused = Set<String>()
        var muted = Set<String>()
        var owner: String?
    }
    private var state: State {
        didSet { defaults.set(try? JSONEncoder().encode(state), forKey: "zime.lan.access.v2") }
    }
    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        state = defaults.data(forKey: "zime.lan.access.v2").flatMap { try? JSONDecoder().decode(State.self, from: $0) } ?? State()
    }
    private var seen: [String: Date] = [:]
    public func touch(_ id: String) { seen[id] = Date() }
    public var online: [String] { seen.filter { $0.value.timeIntervalSinceNow > -10 && state.grants[$0.key] != nil }.map(\.key) }
    public var grants: [String:String] { state.grants }
    public var paused: Set<String> { state.paused }
    public var muted: Set<String> { state.muted }
    public var owner: String? { state.owner }
    public func issue(_ id: String) -> String {
        let token = "zm2-" + UUID().uuidString.lowercased().prefix(8) + "-" + ClipboardSyncServer.generatePairingCode(length: 32)
        state.grants[id] = token
        return token
    }
    public func revoke(_ id: String) {
        state.grants.removeValue(forKey: id)
        state.paused.remove(id)
        state.muted.remove(id)
        if state.owner == id { state.owner = nil }
    }
    public func clear() { state = State() }
    public func setMuted(_ id: String, _ value: Bool) {
        if value { state.muted.insert(id) } else { state.muted.remove(id) }
    }
    public func setPaused(_ id: String, _ value: Bool) {
        if value { state.paused.insert(id) } else { state.paused.remove(id) }
    }
    public func transfer(to id: String?) {
        state.owner = id
        if let id { state.paused.remove(id); state.muted.remove(id) }
    }
}
