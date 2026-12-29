import Foundation
import CZimeCore

/// Serialized off the input thread. Only the compact, approved view is used by ASR.
public final class VoiceMemory {
    private let queue = DispatchQueue(label: "zime.voice.memory", qos: .utility)
    private let lock = NSLock()
    private let file: URL
    private let engine: RimeEngine
    private var view: [String:Any] = [:]

    public init(directory: String, engine: RimeEngine = .shared) {
        file = URL(fileURLWithPath:directory).appendingPathComponent("voice-memory-v1.json")
        self.engine = engine
        queue.async { _ = self.execute(["op":"status"]) }
    }

    public var hot: [String] {
        lock.lock(); defer { lock.unlock() }
        return view["hot"] as? [String] ?? []
    }

    public var wire: String? {
        lock.lock(); defer { lock.unlock() }
        return view["enabled"] as? Bool == true ? view["wire"] as? String : nil
    }

    public func corrected(_ text: String) -> String {
        lock.lock()
        let rules = view["rules"] as? [String:String] ?? [:]
        lock.unlock()
        guard !rules.isEmpty else { return text }
        let keys = rules.keys.sorted { $0.count > $1.count }
        var rest = text[...], output = ""
        while !rest.isEmpty {
            if let key = keys.first(where: { rest.hasPrefix($0) }) {
                output += rules[key]!
                rest = rest.dropFirst(key.count)
            } else { output.append(rest.removeFirst()) }
        }
        return output
    }

    public func hear(_ text: String, confirmed: [String] = []) {
        guard !text.isEmpty, text.utf8.count <= 8192 else { return }
        queue.async { _ = self.execute(["op":"hear", "text":text, "confirmed":confirmed]) }
    }

    public func command(_ request: [String:Any]) -> [String:Any] {
        queue.sync { execute(request) }
    }

    private func execute(_ request: [String:Any]) -> [String:Any] {
        do {
            let original = FileManager.default.fileExists(atPath:file.path)
                ? try String(contentsOf:file,encoding:.utf8) : "{}"
            let input = try JSONSerialization.data(withJSONObject:request)
            guard let json = String(data:input,encoding:.utf8),
                  let ptr = zime_voice_memory(original,json) else { return ["error":"语音学习引擎不可用"] }
            defer { zime_string_free(ptr) }
            let data = Data(String(cString:ptr).utf8)
            guard let result = try JSONSerialization.jsonObject(with:data) as? [String:Any],
                  let state = result["state"] as? String, let next = result["view"] as? [String:Any] else {
                let error = (try? JSONSerialization.jsonObject(with:data) as? [String:Any])?["error"] as? String
                return ["error":error ?? "无法处理语音记忆"]
            }
            if state != original {
                try Data(state.utf8).write(to:file,options:.atomic)
                try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:file.path)
            }
            lock.lock(); view = next; lock.unlock()
            if let rows = next["rows"] as? String, !rows.isEmpty, engine.mergeVoiceRows(rows) {
                return execute(["op":"ack"])
            }
            return next.filter { ["enabled","rules","recent","total"].contains($0.key) }
                .merging(["pending": (next["rows"] as? String)?.isEmpty == false]) { _,new in new }
        } catch { return ["error":"无法读写语音记忆"] }
    }
}
