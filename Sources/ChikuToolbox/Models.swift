import Foundation

enum Category: String, CaseIterable, Identifiable {
    case video = "Video", images = "Images", docs = "PDF & Docs",
         textAudio = "Text & Audio", filesMac = "Files & Mac", cleanup = "Cleanup"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .video: return "film"
        case .images: return "photo"
        case .docs: return "doc.richtext"
        case .textAudio: return "waveform"
        case .filesMac: return "folder"
        case .cleanup: return "sparkles"
        }
    }
}

enum Tool: String, CaseIterable, Identifiable {
    case compressVideo, convertVideo, trimVideo, videoToGIF, downloadVideo
    case removeBackground, resizeImage, blurFaces, removeMetadata, beautifyScreenshot
    case mergePDF, splitPDF, compressPDF, signPDF, redactPDF, pdfToWord
    case transcribe, extractText, cleanAudio, recordAudio
    case batchRename, findDuplicates, qrCode, storageExplorer, batteryHealth, keepAwake
    case largeOldFiles, cacheCleaner, appUninstaller, loginItems, trashManager, diskBreakdown

    var id: String { rawValue }
    var category: Category {
        switch self {
        case .compressVideo, .convertVideo, .trimVideo, .videoToGIF, .downloadVideo: return .video
        case .removeBackground, .resizeImage, .blurFaces, .removeMetadata, .beautifyScreenshot: return .images
        case .mergePDF, .splitPDF, .compressPDF, .signPDF, .redactPDF, .pdfToWord: return .docs
        case .transcribe, .extractText, .cleanAudio, .recordAudio: return .textAudio
        case .batchRename, .findDuplicates, .qrCode, .storageExplorer, .batteryHealth, .keepAwake: return .filesMac
        case .largeOldFiles, .cacheCleaner, .appUninstaller, .loginItems, .trashManager, .diskBreakdown: return .cleanup
        }
    }
    var title: String {
        switch self {
        case .compressVideo: return "Compress Video"
        case .convertVideo: return "Convert Video"
        case .trimVideo: return "Trim Video"
        case .videoToGIF: return "Video to GIF"
        case .downloadVideo: return "Download Video"
        case .removeBackground: return "Remove Background"
        case .resizeImage: return "Resize / Convert Image"
        case .blurFaces: return "Blur Faces"
        case .removeMetadata: return "Remove Metadata"
        case .beautifyScreenshot: return "Beautify Screenshot"
        case .mergePDF: return "Merge PDFs"
        case .splitPDF: return "Split PDF"
        case .compressPDF: return "Compress PDF"
        case .signPDF: return "Sign PDF"
        case .redactPDF: return "Redact PDF"
        case .pdfToWord: return "PDF to Word"
        case .transcribe: return "Transcribe"
        case .extractText: return "Extract Text (OCR)"
        case .cleanAudio: return "Clean Up Audio"
        case .recordAudio: return "Record Audio"
        case .batchRename: return "Batch Rename"
        case .findDuplicates: return "Find Duplicates"
        case .qrCode: return "QR Code"
        case .storageExplorer: return "Storage Explorer"
        case .batteryHealth: return "Battery Health"
        case .keepAwake: return "Keep Awake"
        case .largeOldFiles: return "Large & Old Files"
        case .cacheCleaner: return "Caches & Logs"
        case .appUninstaller: return "App Uninstaller"
        case .loginItems: return "Login Items"
        case .trashManager: return "Trash"
        case .diskBreakdown: return "Disk Breakdown"
        }
    }
    var subtitle: String {
        switch self {
        case .compressVideo: return "Shrink a video, keep it looking good"
        case .convertVideo: return "MP4, MOV or M4V"
        case .trimVideo: return "Keep only the part you want"
        case .videoToGIF: return "Short clip to animated GIF"
        case .downloadVideo: return "Save a video from a link (yt-dlp)"
        case .removeBackground: return "Transparent PNG of the subject"
        case .resizeImage: return "Scale and convert to PNG/JPEG"
        case .blurFaces: return "Pixelate every face found"
        case .removeMetadata: return "Strip location, camera and date info"
        case .beautifyScreenshot: return "Gradient backdrop, padding, shadow"
        case .mergePDF: return "Combine PDFs into one"
        case .splitPDF: return "One file per page, or a page range"
        case .compressPDF: return "Smaller PDF for emailing"
        case .signPDF: return "Place your signature text on a page"
        case .redactPDF: return "Black out words so they are gone"
        case .pdfToWord: return "Extract text into a .docx"
        case .transcribe: return "Speech to text, on this Mac"
        case .extractText: return "Text from images and scans"
        case .cleanAudio: return "Reduce noise, even out volume (ffmpeg)"
        case .recordAudio: return "Microphone to an .m4a file"
        case .batchRename: return "Rename many files with a pattern"
        case .findDuplicates: return "Identical files by content hash"
        case .qrCode: return "Make or read QR codes"
        case .storageExplorer: return "What is filling a folder"
        case .batteryHealth: return "Charge, cycles and condition"
        case .keepAwake: return "Stop sleep for a while"
        case .largeOldFiles: return "Find big or forgotten files"
        case .cacheCleaner: return "Rebuildable caches, with sizes"
        case .appUninstaller: return "App plus its leftover files"
        case .loginItems: return "What opens when you log in"
        case .trashManager: return "See and empty the Trash"
        case .diskBreakdown: return "Where your disk space went"
        }
    }
    var icon: String {
        switch self {
        case .compressVideo: return "arrow.down.right.and.arrow.up.left"
        case .convertVideo: return "arrow.triangle.2.circlepath"
        case .trimVideo: return "scissors"
        case .videoToGIF: return "photo.stack"
        case .downloadVideo: return "arrow.down.circle"
        case .removeBackground: return "person.crop.rectangle"
        case .resizeImage: return "arrow.up.left.and.arrow.down.right"
        case .blurFaces: return "face.dashed"
        case .removeMetadata: return "eye.slash"
        case .beautifyScreenshot: return "sparkles.rectangle.stack"
        case .mergePDF: return "doc.on.doc"
        case .splitPDF: return "doc.on.doc.fill"
        case .compressPDF: return "archivebox"
        case .signPDF: return "signature"
        case .redactPDF: return "rectangle.fill.on.rectangle.fill"
        case .pdfToWord: return "doc.text"
        case .transcribe: return "text.bubble"
        case .extractText: return "text.viewfinder"
        case .cleanAudio: return "waveform.badge.mic"
        case .recordAudio: return "mic.circle"
        case .batchRename: return "pencil.and.list.clipboard"
        case .findDuplicates: return "doc.on.doc"
        case .qrCode: return "qrcode"
        case .storageExplorer: return "internaldrive"
        case .batteryHealth: return "battery.75percent"
        case .keepAwake: return "cup.and.saucer"
        case .largeOldFiles: return "externaldrive.badge.magnifyingglass"
        case .cacheCleaner: return "trash.slash"
        case .appUninstaller: return "xmark.bin"
        case .loginItems: return "person.crop.circle.badge.clock"
        case .trashManager: return "trash"
        case .diskBreakdown: return "chart.pie"
        }
    }
    /// File types accepted by drag & drop / picker (empty = no file input)
    var acceptedExtensions: [String] {
        switch category {
        case .video: return tool == .downloadVideo ? [] : ["mp4", "mov", "m4v", "avi", "mkv", "webm"]
        case .images: return ["png", "jpg", "jpeg", "heic", "tiff", "webp", "gif", "bmp"]
        case .docs: return ["pdf"]
        case .textAudio:
            if self == .extractText { return ["png", "jpg", "jpeg", "heic", "tiff", "pdf"] }
            if self == .recordAudio { return [] }
            return ["mp3", "m4a", "wav", "mp4", "mov", "aac", "flac"]
        case .filesMac, .cleanup: return []
        }
    }
    private var tool: Tool { self }
}
