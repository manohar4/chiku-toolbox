import Foundation
import AppKit
import UniformTypeIdentifiers

enum ToolError: LocalizedError {
    case message(String)
    var errorDescription: String? { if case .message(let m) = self { return m }; return nil }
}

enum Output {
    /// ~/Downloads/ChikuToolbox/<date>/ — originals are never modified.
    static func folder() throws -> URL {
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads")
        let fmt = DateFormatter(); fmt.dateFormat = "yyyy-MM-dd_HHmmss"
        let dir = downloads.appendingPathComponent("ChikuToolbox/\(fmt.string(from: Date()))")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
    static func reveal(_ url: URL) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
}

enum Shell {
    static func which(_ name: String) -> String? {
        for dir in ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin"] {
            let p = "\(dir)/\(name)"
            if FileManager.default.isExecutableFile(atPath: p) { return p }
        }
        return nil
    }
    @discardableResult
    static func run(_ launchPath: String, _ args: [String]) throws -> String {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: launchPath)
        proc.arguments = args
        let pipe = Pipe(); proc.standardOutput = pipe; proc.standardError = pipe
        try proc.run()
        // Read before waiting: tools like ffmpeg/yt-dlp print a lot, and
        // waiting first deadlocks once the pipe buffer fills.
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        let out = String(data: data, encoding: .utf8) ?? ""
        if proc.terminationStatus != 0 {
            let tail = out.split(separator: "\n").suffix(6).joined(separator: "\n")
            throw ToolError.message(tail.isEmpty
                ? "That didn't work (exit code \(proc.terminationStatus))."
                : "That didn't work:\n\(tail)")
        }
        return out
    }
    static func require(_ name: String, installHint: String) throws -> String {
        guard let path = which(name) else {
            throw ToolError.message("\(name) is not installed. Install it with: \(installHint)")
        }
        return path
    }
}

enum Picker {
    static func files(extensions: [String], multiple: Bool = false) -> [URL] {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = multiple
        panel.canChooseDirectories = false
        if !extensions.isEmpty {
            panel.allowedContentTypes = extensions.compactMap { UTType(filenameExtension: $0) }
        }
        return panel.runModal() == .OK ? panel.urls : []
    }
    static func folder() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true; panel.canChooseFiles = false
        return panel.runModal() == .OK ? panel.url : nil
    }
}

extension URL {
    var sizeString: String {
        let bytes = (try? resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        return ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }
}

func humanBytes(_ bytes: Int64) -> String {
    ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
}
