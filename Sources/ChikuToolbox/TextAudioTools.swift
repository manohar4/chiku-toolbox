import Combine
import Foundation
import Vision
import Speech
import AVFoundation
import PDFKit
import AppKit

enum TextAudioTools {
    static func ocr(_ input: URL) throws -> String {
        var images: [CGImage] = []
        if input.pathExtension.lowercased() == "pdf" {
            let doc = try PDFTools.open(input)
            for i in 0..<doc.pageCount {
                guard let page = doc.page(at: i) else { continue }
                let b = page.bounds(for: .mediaBox)
                let img = page.thumbnail(of: NSSize(width: b.width * 2, height: b.height * 2), for: .mediaBox)
                if let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) { images.append(cg) }
            }
        } else {
            images = [try ImageTools.loadCGImage(input)]
        }
        var lines: [String] = []
        for image in images {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
            for obs in request.results ?? [] {
                if let top = obs.topCandidates(1).first { lines.append(top.string) }
            }
        }
        guard !lines.isEmpty else { throw ToolError.message("No text found.") }
        return lines.joined(separator: "\n")
    }

    static func transcribe(_ input: URL) async throws -> String {
        let status = await withCheckedContinuation { cont in
            SFSpeechRecognizer.requestAuthorization { cont.resume(returning: $0) }
        }
        guard status == .authorized else {
            throw ToolError.message("Speech Recognition permission was not granted. Allow it in System Settings > Privacy & Security > Speech Recognition.")
        }
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-IN")) ?? SFSpeechRecognizer(),
              recognizer.isAvailable else {
            throw ToolError.message("Speech recognizer is not available right now.")
        }
        // Speech wants an audio file; pull the audio track out of videos first.
        var audioURL = input
        if ["mp4", "mov", "m4v"].contains(input.pathExtension.lowercased()) {
            audioURL = try await extractAudio(input)
        }
        let request = SFSpeechURLRecognitionRequest(url: audioURL)
        request.shouldReportPartialResults = false
        if recognizer.supportsOnDeviceRecognition { request.requiresOnDeviceRecognition = true }
        return try await withCheckedThrowingContinuation { cont in
            var done = false
            recognizer.recognitionTask(with: request) { result, error in
                guard !done else { return }
                if let error { done = true; cont.resume(throwing: error); return }
                if let result, result.isFinal {
                    done = true
                    cont.resume(returning: result.bestTranscription.formattedString)
                }
            }
        }
    }

    static func extractAudio(_ input: URL) async throws -> URL {
        let asset = AVURLAsset(url: input)
        guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
            throw ToolError.message("Couldn't read the audio track of that video.")
        }
        let out = FileManager.default.temporaryDirectory
            .appendingPathComponent("chiku-audio-\(UUID().uuidString).m4a")
        session.outputURL = out
        session.outputFileType = .m4a
        await session.export()
        guard session.status == .completed else {
            throw ToolError.message("Couldn't extract audio from that video.")
        }
        return out
    }

    static func cleanAudio(_ input: URL) throws -> URL {
        let ffmpeg = try Shell.require("ffmpeg", installHint: "brew install ffmpeg")
        let out = try Output.folder().appendingPathComponent(
            input.deletingPathExtension().lastPathComponent + "-clean.m4a")
        try Shell.run(ffmpeg, ["-y", "-i", input.path,
                               "-af", "afftdn=nf=-25,loudnorm=I=-16:TP=-1.5:LRA=11",
                               "-c:a", "aac", out.path])
        return out
    }

    static func saveText(_ text: String, name: String) throws -> URL {
        let out = try Output.folder().appendingPathComponent(name + ".txt")
        try text.write(to: out, atomically: true, encoding: .utf8)
        return out
    }
}

final class AudioRecorder: ObservableObject {
    @Published var isRecording = false
    private var recorder: AVAudioRecorder?
    private var fileURL: URL?

    func start() throws {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: break
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { _ in }
            throw ToolError.message("Allow microphone access in the prompt, then tap Start again.")
        default:
            throw ToolError.message("Microphone is blocked. Allow it in System Settings > Privacy & Security > Microphone.")
        }
        let dir = try Output.folder()
        let url = dir.appendingPathComponent("recording.m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44100, AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]
        recorder = try AVAudioRecorder(url: url, settings: settings)
        fileURL = url
        guard recorder?.record() == true else { throw ToolError.message("Microphone could not start. Check mic permission.") }
        isRecording = true
    }
    func stop() -> URL? {
        recorder?.stop(); isRecording = false
        return fileURL
    }
}
