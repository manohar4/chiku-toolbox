import Foundation

/// Pure, platform-independent logic for Chiku Toolbox.
///
/// Foundation only (no AppKit/SwiftUI), so this target also compiles
/// and is testable on Linux.
public enum CoreLogic {

    // MARK: - Batch rename

    /// Builds a new base name (no extension) from a pattern.
    ///
    /// - Parameters:
    ///   - pattern: May contain `{n}` (1-based number), `{n:03}`
    ///     (zero-padded to the given width, e.g. `001`), and `{name}`
    ///     (the original base name). Unknown placeholders are left as-is.
    ///   - index: Zero-based position of the file in the batch, so the
    ///     first file (`index == 0`) gets `{n} == 1`.
    ///   - originalName: Original file name, with or without extension.
    ///     Only its base name is used for `{name}`.
    /// - Returns: The new base name. Extension handling is the caller's job.
    public static func renameName(pattern: String, index: Int, originalName: String) -> String {
        let number = index + 1
        let base = baseName(of: originalName)

        var result = ""
        var rest = Substring(pattern)
        while let open = rest.firstIndex(of: "{") {
            result += rest[..<open]
            let afterOpen = rest.index(after: open)
            guard let close = rest[afterOpen...].firstIndex(of: "}") else {
                // Unclosed "{" — keep the remainder literally.
                result += rest[open...]
                rest = ""
                break
            }
            let token = rest[afterOpen..<close]
            result += replacement(for: token, number: number, base: base)
                ?? String(rest[open...close])
            rest = rest[rest.index(after: close)...]
        }
        result += rest
        return result
    }

    /// Returns the substitution for one `{...}` token, or `nil` if unknown.
    private static func replacement(for token: Substring, number: Int, base: String) -> String? {
        if token == "name" {
            return base
        }
        if token == "n" {
            return String(number)
        }
        // {n:03} — zero-pad to width 3. {n:3} pads with spaces.
        if token.hasPrefix("n:") {
            let format = token.dropFirst(2)
            guard !format.isEmpty, format.allSatisfy({ $0.isNumber }) else { return nil }
            let zeroPadded = format.hasPrefix("0") && format.count > 1
            guard let width = Int(format), width > 0, width <= 18 else { return nil }
            let digits = String(abs(number))
            guard digits.count < width else { return String(number) }
            let padding = String(repeating: zeroPadded ? "0" : " ", count: width - digits.count)
            return (number < 0 ? "-" : "") + padding + digits
        }
        return nil
    }

    /// Strips the last extension: "archive.tar.gz" -> "archive.tar",
    /// ".gitignore" -> ".gitignore", "photo" -> "photo".
    private static func baseName(of fileName: String) -> String {
        guard let dot = fileName.lastIndex(of: "."),
              dot != fileName.startIndex else {
            return fileName
        }
        return String(fileName[..<dot])
    }

    // MARK: - PDF page ranges

    /// Parses a 1-based page range into sorted, de-duplicated 0-based pages.
    ///
    /// Accepts `""` (all pages), a single page (`"3"`), a range (`"2-5"`),
    /// and comma-separated combinations (`"1, 3, 5-7"`). Whitespace around
    /// numbers, commas, and hyphens is ignored.
    ///
    /// - Returns: 0-based page indices, or `nil` if the text is invalid:
    ///   non-numeric, page 0, a reversed range, or a page beyond
    ///   `pageCount`.
    public static func parsePageRange(_ text: String, pageCount: Int) -> [Int]? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return pageCount > 0 ? Array(0..<pageCount) : []
        }
        guard pageCount > 0 else { return nil }

        var pages = Set<Int>()
        for part in trimmed.split(separator: ",", omittingEmptySubsequences: false) {
            let piece = part.trimmingCharacters(in: .whitespaces)
            guard !piece.isEmpty else { return nil }

            let bounds = piece.split(separator: "-", omittingEmptySubsequences: false)
            switch bounds.count {
            case 1:
                guard let page = pageNumber(bounds[0]), page <= pageCount else { return nil }
                pages.insert(page - 1)
            case 2:
                guard let start = pageNumber(bounds[0]),
                      let end = pageNumber(bounds[1]),
                      start <= end, end <= pageCount else { return nil }
                for page in start...end { pages.insert(page - 1) }
            default:
                return nil
            }
        }
        return pages.sorted()
    }

    /// Parses a strictly positive decimal page number ("03" is fine,
    /// "+3", "3.0", and "0" are not).
    private static func pageNumber(_ text: Substring) -> Int? {
        let digits = text.trimmingCharacters(in: .whitespaces)
        guard !digits.isEmpty,
              digits.allSatisfy({ $0.isASCII && $0.isNumber }),
              let value = Int(digits), value >= 1 else {
            return nil
        }
        return value
    }

    // MARK: - Wi-Fi QR codes

    /// Builds the standard Wi-Fi QR payload:
    /// `WIFI:T:WPA;S:<ssid>;P:<password>;;`
    ///
    /// `\`, `;`, `,`, `:`, and `"` in the SSID/password are backslash-escaped,
    /// as the format requires. An empty password produces an open-network
    /// payload (`WIFI:T:nopass;S:<ssid>;;`) instead.
    public static func wifiQRPayload(ssid: String, password: String) -> String {
        let escapedSSID = escapeWiFiField(ssid)
        if password.isEmpty {
            return "WIFI:T:nopass;S:\(escapedSSID);;"
        }
        return "WIFI:T:WPA;S:\(escapedSSID);P:\(escapeWiFiField(password));;"
    }

    private static func escapeWiFiField(_ field: String) -> String {
        var result = ""
        for character in field {
            if "\\;,:\"".contains(character) {
                result.append("\\")
            }
            result.append(character)
        }
        return result
    }

    // MARK: - XML escaping

    /// Escapes the five XML special characters: `& < > " '`.
    public static func xmlEscape(_ text: String) -> String {
        var result = ""
        result.reserveCapacity(text.count)
        for character in text {
            switch character {
            case "&": result += "&amp;"
            case "<": result += "&lt;"
            case ">": result += "&gt;"
            case "\"": result += "&quot;"
            case "'": result += "&apos;"
            default: result.append(character)
            }
        }
        return result
    }

    // MARK: - Duplicate detection

    /// Groups file paths that share the same content hash.
    ///
    /// - Parameter hashes: Map of file path to content hash. Entries with
    ///   an empty hash are ignored (hash unknown, not a duplicate).
    /// - Returns: Only groups with more than one path. Paths within a group
    ///   are sorted, and groups are sorted by their first path, so the
    ///   result is deterministic.
    public static func duplicateGroups(hashes: [String: String]) -> [[String]] {
        var pathsByHash: [String: [String]] = [:]
        for (path, hash) in hashes where !hash.isEmpty {
            pathsByHash[hash, default: []].append(path)
        }
        return pathsByHash.values
            .filter { $0.count > 1 }
            .map { $0.sorted() }
            .sorted { $0[0] < $1[0] }
    }

    // MARK: - Byte sizes

    /// Formats a byte count the way Finder does (1000-based):
    /// `512 B`, `1.0 KB`, `1.5 MB`, `2.3 GB`, …
    public static func humanBytes(_ bytes: Int64) -> String {
        let units = ["B", "KB", "MB", "GB", "TB", "PB", "EB"]
        let sign = bytes < 0 ? "-" : ""
        var value = Double(bytes.magnitude)
        var unit = 0
        while value >= 1000, unit < units.count - 1 {
            value /= 1000
            unit += 1
        }
        if unit == 0 {
            return "\(sign)\(bytes.magnitude) B"
        }
        // Rounding can push e.g. 999.95 KB up to "1000.0 KB"; promote it.
        if value >= 999.95, unit < units.count - 1 {
            value /= 1000
            unit += 1
        }
        let formatted = String(
            format: "%.1f",
            locale: Locale(identifier: "en_US_POSIX"),
            value
        )
        return "\(sign)\(formatted) \(units[unit])"
    }

    /// Convenience overload for `Int` byte counts.
    public static func humanBytes(_ bytes: Int) -> String {
        humanBytes(Int64(bytes))
    }
}

// MARK: - Cleanup safety logic

public enum CleanupLogic {
    /// Paths we will never offer to trash, whatever the scan finds.
    public static let protectedPrefixes = [
        "/System", "/usr", "/bin", "/sbin", "/etc", "/private/etc",
        "/private/var/db", "/Library/Apple", "/Applications/Utilities"
    ]

    /// A path may be offered for cleanup only if it lives under the user's
    /// home folder (or is a third-party app in /Applications) and is not
    /// in a system-protected location. The home folder itself is never ok.
    public static func isSafeToOffer(path: String, home: String) -> Bool {
        let p = normalize(path), h = normalize(home)
        guard !p.isEmpty, p != "/", p != h else { return false }
        for prefix in protectedPrefixes where p == prefix || p.hasPrefix(prefix + "/") {
            return false
        }
        if p.hasPrefix(h + "/") { return true }
        // Third-party apps: /Applications/<Name>.app only, nothing deeper
        // at scan time (leftovers live under home and pass the check above).
        if p.hasPrefix("/Applications/"), p.hasSuffix(".app"),
           !p.dropFirst("/Applications/".count).contains("/") {
            return true
        }
        return false
    }

    private static func normalize(_ path: String) -> String {
        var p = path
        while p.count > 1, p.hasSuffix("/") { p.removeLast() }
        return p
    }

    /// Known rebuildable cache/log locations, relative to home.
    /// (label, relative path) — sizes are measured at scan time.
    public static let cacheLocations: [(label: String, relativePath: String)] = [
        ("User caches", "Library/Caches"),
        ("User logs", "Library/Logs"),
        ("Xcode DerivedData", "Library/Developer/Xcode/DerivedData"),
        ("Xcode archives", "Library/Developer/Xcode/Archives"),
        ("iOS device backups", "Library/Application Support/MobileSync/Backup"),
        ("Safari cache", "Library/Containers/com.apple.Safari/Data/Library/Caches"),
        ("Chrome cache", "Library/Caches/Google/Chrome"),
        ("Homebrew cache", "Library/Caches/Homebrew"),
        ("npm cache", ".npm/_cacache"),
        ("pip cache", "Library/Caches/pip"),
        ("Trash", ".Trash")
    ]

    /// Where an app typically leaves files, relative to home, given its
    /// bundle ID and display name. Candidates only — caller checks existence.
    public static func leftoverRelativePaths(bundleID: String, appName: String) -> [String] {
        var paths: [String] = []
        if !bundleID.isEmpty {
            paths += [
                "Library/Application Support/\(bundleID)",
                "Library/Caches/\(bundleID)",
                "Library/Preferences/\(bundleID).plist",
                "Library/Containers/\(bundleID)",
                "Library/Group Containers/\(bundleID)",
                "Library/Logs/\(bundleID)",
                "Library/Saved Application State/\(bundleID).savedState",
                "Library/WebKit/\(bundleID)",
                "Library/HTTPStorages/\(bundleID)",
                "Library/Cookies/\(bundleID).binarycookies"
            ]
        }
        if !appName.isEmpty, appName != bundleID {
            paths += [
                "Library/Application Support/\(appName)",
                "Library/Caches/\(appName)",
                "Library/Logs/\(appName)"
            ]
        }
        return paths
    }

    public enum FileFlag: Equatable { case large, old, largeAndOld, normal }

    public static func classify(sizeBytes: Int64, ageDays: Int,
                                largeThreshold: Int64 = 100_000_000,
                                oldThresholdDays: Int = 365) -> FileFlag {
        let large = sizeBytes >= largeThreshold
        let old = ageDays >= oldThresholdDays
        switch (large, old) {
        case (true, true): return .largeAndOld
        case (true, false): return .large
        case (false, true): return .old
        case (false, false): return .normal
        }
    }

    /// Apple/system bundle IDs we refuse to uninstall.
    public static func isSystemBundleID(_ bundleID: String) -> Bool {
        bundleID.hasPrefix("com.apple.")
    }
}
