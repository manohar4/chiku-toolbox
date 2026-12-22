import Foundation
import AppKit
import ChikuCore

struct CleanupItem: Identifiable {
    let id = UUID()
    let url: URL
    let label: String
    let detail: String
    let bytes: Int64
}

enum CleanupTools {
    static var home: URL { FileManager.default.homeDirectoryForCurrentUser }

    static func size(of url: URL) -> Int64 {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { return 0 }
        if !isDir.boolValue {
            return Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        }
        var total: Int64 = 0
        if let walker = fm.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey],
                                      options: [.skipsHiddenFiles]) {
            for case let file as URL in walker {
                let v = try? file.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
                if v?.isRegularFile == true { total += Int64(v?.fileSize ?? 0) }
            }
        }
        return total
    }

    /// Move to Trash — never permanent delete. Refuses protected paths.
    @discardableResult
    static func trash(_ urls: [URL]) -> (moved: Int, bytes: Int64, failures: [String]) {
        var moved = 0, bytes: Int64 = 0, failures: [String] = []
        for url in urls {
            guard CleanupLogic.isSafeToOffer(path: url.path, home: home.path) else {
                failures.append("\(url.lastPathComponent): protected location, skipped")
                continue
            }
            let size = size(of: url)
            do {
                try FileManager.default.trashItem(at: url, resultingItemURL: nil)
                moved += 1; bytes += size
            } catch {
                failures.append("\(url.lastPathComponent): \(error.localizedDescription)")
            }
        }
        return (moved, bytes, failures)
    }

    // MARK: Large & old files
    static func scanLargeOld(in folder: URL, limit: Int = 200) -> [CleanupItem] {
        let fm = FileManager.default
        guard let walker = fm.enumerator(
            at: folder,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { return [] }
        var items: [CleanupItem] = []
        let now = Date()
        for case let url as URL in walker {
            let v = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey])
            guard v?.isRegularFile == true, let size = v?.fileSize else { continue }
            let ageDays = v?.contentModificationDate.map { Int(now.timeIntervalSince($0) / 86_400) } ?? 0
            let flag = CleanupLogic.classify(sizeBytes: Int64(size), ageDays: ageDays)
            guard flag != .normal else { continue }
            let tag = flag == .largeAndOld ? "Large + old" : (flag == .large ? "Large" : "Old")
            items.append(CleanupItem(url: url, label: url.lastPathComponent,
                                     detail: "\(tag) · \(ageDays) days old · \(url.deletingLastPathComponent().path)",
                                     bytes: Int64(size)))
        }
        return Array(items.sorted { $0.bytes > $1.bytes }.prefix(limit))
    }

    // MARK: Caches & logs
    static func scanCaches() -> [CleanupItem] {
        CleanupLogic.cacheLocations.compactMap { location in
            let url = home.appendingPathComponent(location.relativePath)
            guard FileManager.default.fileExists(atPath: url.path) else { return nil }
            let bytes = size(of: url)
            guard bytes > 0 else { return nil }
            return CleanupItem(url: url, label: location.label,
                               detail: "~/\(location.relativePath) — contents go to Trash, folder stays",
                               bytes: bytes)
        }.sorted { $0.bytes > $1.bytes }
    }

    /// For cache folders, trash the contents, keep the folder itself.
    static func trashContents(of folders: [URL]) -> (moved: Int, bytes: Int64, failures: [String]) {
        var children: [URL] = []
        for folder in folders {
            let kids = (try? FileManager.default.contentsOfDirectory(
                at: folder, includingPropertiesForKeys: nil)) ?? []
            children += kids
        }
        return trash(children)
    }

    // MARK: App uninstaller
    static func appLeftovers(appURL: URL) throws -> [CleanupItem] {
        guard appURL.pathExtension == "app",
              let bundle = Bundle(url: appURL),
              let bundleID = bundle.bundleIdentifier else {
            throw ToolError.message("Pick an app (.app) from Applications.")
        }
        guard !CleanupLogic.isSystemBundleID(bundleID) else {
            throw ToolError.message("That's an Apple system app — it can't (and shouldn't) be uninstalled.")
        }
        let name = appURL.deletingPathExtension().lastPathComponent
        var items = [CleanupItem(url: appURL, label: "\(name).app",
                                 detail: "The app itself · \(bundleID)", bytes: size(of: appURL))]
        for relative in CleanupLogic.leftoverRelativePaths(bundleID: bundleID, appName: name) {
            let url = home.appendingPathComponent(relative)
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            items.append(CleanupItem(url: url, label: url.lastPathComponent,
                                     detail: "~/\(relative)", bytes: size(of: url)))
        }
        return items
    }

    // MARK: Login items (view + reveal; changing them stays in System Settings)
    static func loginItems() -> [CleanupItem] {
        var items: [CleanupItem] = []
        let agents = home.appendingPathComponent("Library/LaunchAgents")
        let plists = (try? FileManager.default.contentsOfDirectory(
            at: agents, includingPropertiesForKeys: nil)) ?? []
        for plist in plists where plist.pathExtension == "plist" {
            items.append(CleanupItem(url: plist, label: plist.deletingPathExtension().lastPathComponent,
                                     detail: "Launch agent · ~/Library/LaunchAgents",
                                     bytes: size(of: plist)))
        }
        if let out = try? Shell.run("/usr/bin/osascript", ["-e",
            "tell application \"System Events\" to get the name of every login item"]) {
            for name in out.split(separator: ",") {
                let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    items.append(CleanupItem(url: agents, label: trimmed,
                                             detail: "Opens at login (manage in System Settings)",
                                             bytes: 0))
                }
            }
        }
        return items
    }

    // MARK: Trash
    static func trashContents() -> [CleanupItem] {
        let trash = home.appendingPathComponent(".Trash")
        let kids = (try? FileManager.default.contentsOfDirectory(
            at: trash, includingPropertiesForKeys: nil)) ?? []
        return kids.map { CleanupItem(url: $0, label: $0.lastPathComponent,
                                      detail: "In Trash", bytes: size(of: $0)) }
            .sorted { $0.bytes > $1.bytes }
    }

    static func emptyTrash() throws {
        // The one permanent action in Cleanup — only behind an explicit
        // confirmation in the UI, exactly like Finder's Empty Trash.
        _ = try Shell.run("/usr/bin/osascript", ["-e",
            "tell application \"Finder\" to empty the trash"])
    }

    // MARK: Disk breakdown
    static func diskBreakdown() -> (rows: [CleanupItem], freeBytes: Int64, totalBytes: Int64) {
        let values = try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey,
                                                         .volumeTotalCapacityKey])
        let free = values?.volumeAvailableCapacityForImportantUsage ?? 0
        let total = Int64(values?.volumeTotalCapacity ?? 0)
        let names = ["Documents", "Downloads", "Desktop", "Pictures", "Movies", "Music", "Library"]
        let rows = names.map { name -> CleanupItem in
            let url = home.appendingPathComponent(name)
            return CleanupItem(url: url, label: name, detail: "~/\(name)", bytes: size(of: url))
        }.sorted { $0.bytes > $1.bytes }
        return (rows, free, total)
    }
}
