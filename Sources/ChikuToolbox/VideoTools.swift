import Foundation
import AVFoundation
import ImageIO
import UniformTypeIdentifiers
import AppKit

enum VideoTools {
    static func export(_ input: URL, preset: String, ext: String, suffix: String,
                       range: CMTimeRange? = nil) async throws -> URL {
        let asset = AVURLAsset(url: input)
        guard let session = AVAssetExportSession(asset: asset, presetName: preset) else {
            throw ToolError.message("This video format cannot be exported with that preset.")
        }
        let out = try Output.folder().appendingPathComponent(
            input.deletingPathExtension().lastPathComponent + suffix + "." + ext)
        session.outputURL = out
        session.outputFileType = ext == "mov" ? .mov : .mp4
        session.shouldOptimizeForNetworkUse = true
        if let range { session.timeRange = range }
        await session.export()
        if session.status != .completed {
            throw ToolError.message(session.error?.localizedDescription ?? "Export failed.")
        }
        return out
    }

    static func compress(_ input: URL) async throws -> URL {
        try await export(input, preset: AVAssetExportPresetMediumQuality, ext: "mp4", suffix: "-compressed")
    }
    static func convert(_ input: URL, ext: String) async throws -> URL {
        try await export(input, preset: AVAssetExportPresetHighestQuality, ext: ext, suffix: "-converted")
    }
    static func trim(_ input: URL, start: Double, end: Double) async throws -> URL {
        guard end > start else { throw ToolError.message("End time must be after start time.") }
        let range = CMTimeRange(start: CMTime(seconds: start, preferredTimescale: 600),
                                end: CMTime(seconds: end, preferredTimescale: 600))
        return try await export(input, preset: AVAssetExportPresetHighestQuality, ext: "mp4",
                                suffix: "-trimmed", range: range)
    }

    static func gif(_ input: URL, fps: Double = 10, maxWidth: CGFloat = 480) async throws -> URL {
        let asset = AVURLAsset(url: input)
        let duration = try await asset.load(.duration).seconds
        guard duration > 0 else { throw ToolError.message("Could not read video duration.") }
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.maximumSize = CGSize(width: maxWidth, height: maxWidth)
        let frameCount = min(Int(duration * fps), 300)
        let out = try Output.folder().appendingPathComponent(
            input.deletingPathExtension().lastPathComponent + ".gif")
        guard let dest = CGImageDestinationCreateWithURL(
            out as CFURL, UTType.gif.identifier as CFString, frameCount, nil) else {
            throw ToolError.message("Could not create GIF file.")
        }
        let loopProps: [CFString: Any] = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]]
        CGImageDestinationSetProperties(dest, loopProps as CFDictionary)
        let frameProps: [CFString: Any] = [kCGImagePropertyGIFDictionary:
            [kCGImagePropertyGIFDelayTime: 1.0 / fps]]
        for i in 0..<frameCount {
            let t = CMTime(seconds: Double(i) / fps, preferredTimescale: 600)
            let image = try gen.copyCGImage(at: t, actualTime: nil)
            CGImageDestinationAddImage(dest, image, frameProps as CFDictionary)
        }
        guard CGImageDestinationFinalize(dest) else { throw ToolError.message("GIF writing failed.") }
        return out
    }

    static func download(link: String, audioOnly: Bool) throws -> URL {
        let ytdlp = try Shell.require("yt-dlp", installHint: "brew install yt-dlp")
        let dir = try Output.folder()
        var args = ["-o", dir.appendingPathComponent("%(title)s.%(ext)s").path, "--no-playlist"]
        if audioOnly { args += ["-x", "--audio-format", "mp3"] }
        else { args += ["-f", "bv*[ext=mp4]+ba[ext=m4a]/b[ext=mp4]/b", "--merge-output-format", "mp4"] }
        args.append(link)
        try Shell.run(ytdlp, args)
        let files = try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
        guard let file = files.first else { throw ToolError.message("Download finished but no file was found.") }
        return file
    }
}
