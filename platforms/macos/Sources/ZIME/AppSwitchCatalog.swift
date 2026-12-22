import AppKit
import Foundation

/// 列出可配置的 macOS 应用，供 Hub 的“按应用切换中英文”选择器使用。
enum AppSwitchCatalog {
    private struct Entry {
        var bundleId: String
        var name: String
        var running: Bool
    }

    private static let lock = NSLock()
    private static var cached: [Entry] = []
    private static var cachedAt = Date.distantPast
    private static let cacheTTL: TimeInterval = 60

    static func listApps(forceRefresh: Bool = false) -> [[String: Any]] {
        lock.lock()
        defer { lock.unlock() }
        if !forceRefresh, !cached.isEmpty, Date().timeIntervalSince(cachedAt) < cacheTTL {
            return cached.map(payload)
        }

        var entries: [String: Entry] = [:]
        for app in runningApplications() {
            guard let bundleId = app.bundleId, !bundleId.isEmpty else { continue }
            let name = app.name.trimmingCharacters(in: .whitespacesAndNewlines)
            entries[bundleId] = Entry(
                bundleId: bundleId,
                name: name.isEmpty ? bundleId : name,
                running: true
            )
        }

        let home = FileManager.default.homeDirectoryForCurrentUser
        let roots = [
            URL(fileURLWithPath: "/Applications", isDirectory: true),
            URL(fileURLWithPath: "/System/Applications", isDirectory: true),
            home.appendingPathComponent("Applications", isDirectory: true),
        ]
        for root in roots {
            scanApplications(in: root, depth: 0, into: &entries)
        }

        let sorted = entries.values.sorted { lhs, rhs in
            if lhs.running != rhs.running { return lhs.running && !rhs.running }
            let byName = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
            if byName != .orderedSame { return byName == .orderedAscending }
            return lhs.bundleId < rhs.bundleId
        }
        cached = sorted
        cachedAt = Date()
        return sorted.map(payload)
    }

    private static func payload(_ entry: Entry) -> [String: Any] {
        [
            "bundleId": entry.bundleId,
            "name": entry.name,
            "running": entry.running,
        ]
    }

    private static func runningApplications() -> [(bundleId: String?, name: String)] {
        let collect: () -> [(bundleId: String?, name: String)] = {
            NSWorkspace.shared.runningApplications
                .filter { $0.activationPolicy == .regular }
                .map { ($0.bundleIdentifier, $0.localizedName ?? "") }
        }
        if Thread.isMainThread { return collect() }
        return DispatchQueue.main.sync(execute: collect)
    }

    private static func scanApplications(in directory: URL, depth: Int, into entries: inout [String: Entry]) {
        guard depth <= 2,
              let children = try? FileManager.default.contentsOfDirectory(
                  at: directory,
                  includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey],
                  options: [.skipsHiddenFiles]
              ) else { return }
        for url in children {
            if url.pathExtension.lowercased() == "app" {
                addBundle(at: url, into: &entries)
                continue
            }
            guard depth < 2 else { continue }
            let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
            if values?.isDirectory == true, values?.isPackage != true {
                scanApplications(in: url, depth: depth + 1, into: &entries)
            }
        }
    }

    private static func addBundle(at url: URL, into entries: inout [String: Entry]) {
        let bundle = Bundle(url: url)
        let info = bundle?.localizedInfoDictionary ?? bundle?.infoDictionary
        guard let bundleId = (bundle?.bundleIdentifier ?? (info?["CFBundleIdentifier"] as? String))?
            .trimmingCharacters(in: .whitespacesAndNewlines),
            !bundleId.isEmpty else { return }
        let displayName = (info?["CFBundleDisplayName"] as? String)
            ?? (info?["CFBundleName"] as? String)
            ?? url.deletingPathExtension().lastPathComponent
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = trimmed.isEmpty ? bundleId : trimmed
        if var existing = entries[bundleId] {
            if !existing.running, existing.name == existing.bundleId {
                existing.name = name
                entries[bundleId] = existing
            }
            return
        }
        entries[bundleId] = Entry(bundleId: bundleId, name: name, running: false)
    }
}
