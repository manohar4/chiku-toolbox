import Combine
import Foundation
import CryptoKit
import ChikuCore

enum FileTools {
    static func batchRename(files: [URL], pattern: String) throws -> [String] {
        var results: [String] = []
        for (i, file) in files.enumerated() {
            let base = file.deletingPathExtension().lastPathComponent
            let raw = CoreLogic.renameName(pattern: pattern, index: i, originalName: base)
            let newBase = raw.replacingOccurrences(of: "/", with: "-")
                .trimmingCharacters(in: .whitespaces)
            guard !newBase.isEmpty, !newBase.hasPrefix(".") else {
                results.append("\(file.lastPathComponent) → skipped, pattern made an empty name"); continue
            }
            let ext = file.pathExtension
            let dest = file.deletingLastPathComponent()
                .appendingPathComponent(ext.isEmpty ? newBase : "\(newBase).\(ext)")
            if dest == file { results.append("\(file.lastPathComponent) (unchanged)"); continue }
            guard !FileManager.default.fileExists(atPath: dest.path) else {
                results.append("\(file.lastPathComponent) → skipped, \(dest.lastPathComponent) exists"); continue
            }
            try FileManager.default.moveItem(at: file, to: dest)
            results.append("\(file.lastPathComponent) → \(dest.lastPathComponent)")
        }
        return results
    }

    static func sha256(_ url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 1_048_576), !chunk.isEmpty {
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    static func findDuplicates(in folder: URL) throws -> [[String]] {
        var hashes: [String: String] = [:]
        let fm = FileManager.default
        guard let walker = fm.enumerator(at: folder, includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
                                         options: [.skipsHiddenFiles]) else {
            throw ToolError.message("Could not read that folder.")
        }
        // Group by size first; only hash same-size files.
        var bySize: [Int: [URL]] = [:]
        for case let url as URL in walker {
            let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            guard values?.isRegularFile == true, let size = values?.fileSize, size > 0 else { continue }
            bySize[size, default: []].append(url)
        }
        for (_, urls) in bySize where urls.count > 1 {
            for url in urls {
                if let hash = try? sha256(url) { hashes[url.path] = hash }
            }
        }
        return CoreLogic.duplicateGroups(hashes: hashes)
    }

    static func folderSizes(_ folder: URL) throws -> [(name: String, bytes: Int64)] {
        let fm = FileManager.default
        let children = try fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey])
        var rows: [(String, Int64)] = []
        for child in children {
            var total: Int64 = 0
            let isDir = (try? child.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            if isDir, let walker = fm.enumerator(at: child, includingPropertiesForKeys: [.fileSizeKey],
                                           options: [.skipsHiddenFiles]) {
                for case let url as URL in walker {
                    total += Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
                }
            } else {
                total = Int64((try? child.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
            }
            rows.append((child.lastPathComponent, total))
        }
        return rows.sorted { $0.1 > $1.1 }.map { (name: $0.0, bytes: $0.1) }
    }

    static func batteryReport() -> String {
        var parts: [String] = []
        if let batt = try? Shell.run("/usr/bin/pmset", ["-g", "batt"]) {
            parts.append(batt.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        if let info = try? Shell.run("/usr/sbin/system_profiler", ["SPPowerDataType"]) {
            let keep = info.split(separator: "\n").filter {
                let l = $0.lowercased()
                return l.contains("cycle count") || l.contains("maximum capacity")
                    || l.contains("condition") || l.contains("charging")
            }
            if !keep.isEmpty { parts.append(keep.map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: "\n")) }
        }
        return parts.isEmpty ? "No battery info found (desktop Mac?)." : parts.joined(separator: "\n\n")
    }
}

final class KeepAwake: ObservableObject {
    @Published var activeUntil: Date?
    private var proc: Process?
    func start(minutes: Int) {
        stop()
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
        p.arguments = ["-d", "-i", "-t", String(minutes * 60)]
        p.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async { self?.activeUntil = nil; self?.proc = nil }
        }
        try? p.run()
        proc = p
        activeUntil = Date().addingTimeInterval(Double(minutes * 60))
    }
    func stop() { proc?.terminate(); proc = nil; activeUntil = nil }
}
