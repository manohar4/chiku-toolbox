import SwiftUI
import UniformTypeIdentifiers
import ChikuCore

struct ToolView: View {
    let tool: Tool
    @State private var files: [URL] = []
    @State private var folder: URL?
    @State private var text1 = ""
    @State private var text2 = ""
    @State private var number1 = "0"
    @State private var number2 = "10"
    @State private var choice = ""
    @State private var flag = false
    @State private var status = ""
    @State private var outputText = ""
    @State private var busy = false
    @State private var dropTargeted = false
    @StateObject private var recorder = AudioRecorder()
    @StateObject private var keepAwake = KeepAwake()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                controls
                if busy { ProgressView("Working…") }
                if !status.isEmpty {
                    Text(status).font(.callout).textSelection(.enabled)
                        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
                }
                if !outputText.isEmpty {
                    TextEditor(text: $outputText).font(.body.monospaced())
                        .frame(minHeight: 220)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(.quaternary))
                }
                Text("Results go to ~/Downloads/ChikuToolbox/<date>/. Originals are never changed (except Batch Rename, which renames in place).")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding(24)
        }
        .navigationTitle(tool.title)
        .onAppear { choice = defaultChoice }
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image(systemName: tool.icon).font(.system(size: 34))
                .foregroundStyle(.tint)
                .frame(width: 64, height: 64)
                .background(.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
            VStack(alignment: .leading, spacing: 4) {
                Text(tool.title).font(.title2.bold())
                Text(tool.subtitle).foregroundStyle(.secondary)
            }
        }
    }

    private var defaultChoice: String {
        switch tool {
        case .convertVideo: return "mp4"
        case .resizeImage: return "png"
        default: return ""
        }
    }

    @ViewBuilder private var controls: some View {
        switch tool {
        case .downloadVideo:
            TextField("Paste video link", text: $text1).textFieldStyle(.roundedBorder)
            Toggle("Audio only (MP3)", isOn: $flag)
            runButton("Download")
        case .qrCode:
            TextField("Text or link for QR code", text: $text1).textFieldStyle(.roundedBorder)
            HStack {
                runButton("Make QR Code")
                Button("Read QR from Image…") {
                    if let f = Picker.files(extensions: ["png", "jpg", "jpeg", "heic"]).first {
                        runSync { outputText = try ImageTools.readQR(f); return "QR contents shown below." }
                    }
                }
            }
            Text("Wi-Fi QR: type ssid/password as  wifi:YourSSID/YourPassword").font(.caption).foregroundStyle(.secondary)
        case .recordAudio:
            if recorder.isRecording {
                Button("Stop Recording", role: .destructive) {
                    if let url = recorder.stop() { finish(url, "Saved recording") }
                }
            } else {
                Button("Start Recording") {
                    do { try recorder.start(); status = "Recording… speak now." }
                    catch { status = error.localizedDescription }
                }
            }
        case .keepAwake:
            HStack {
                TextField("Minutes", text: $number1).frame(width: 90).textFieldStyle(.roundedBorder)
                Button("Keep Awake") {
                    let mins = max(1, Int(number1) ?? 30)
                    keepAwake.start(minutes: mins)
                    status = "Mac will stay awake for \(mins) minutes."
                }
                Button("Stop") { keepAwake.stop(); status = "Keep Awake stopped." }
            }
        case .batteryHealth:
            runButton("Check Battery")
        case .storageExplorer, .findDuplicates:
            folderPicker
            runButton(tool == .storageExplorer ? "Scan Folder" : "Find Duplicates")
        case .batchRename:
            filePicker(multiple: true)
            TextField("Pattern, e.g. Trip-{n:03} or {name}-edited", text: $text1)
                .textFieldStyle(.roundedBorder)
            runButton("Rename \(files.count) Files")
        default:
            filePicker(multiple: tool == .mergePDF)
            toolOptions
            runButton("Run \(tool.title)")
        }
    }

    @ViewBuilder private var toolOptions: some View {
        switch tool {
        case .trimVideo:
            HStack {
                TextField("Start (sec)", text: $number1).textFieldStyle(.roundedBorder)
                TextField("End (sec)", text: $number2).textFieldStyle(.roundedBorder)
            }
        case .convertVideo:
            Picker("Format", selection: $choice) {
                Text("MP4").tag("mp4"); Text("MOV").tag("mov"); Text("M4V").tag("m4v")
            }.pickerStyle(.segmented).frame(width: 260)
        case .resizeImage:
            HStack {
                TextField("Width (px)", text: $number2).frame(width: 120).textFieldStyle(.roundedBorder)
                Picker("Format", selection: $choice) {
                    Text("PNG").tag("png"); Text("JPEG").tag("jpg")
                }.pickerStyle(.segmented).frame(width: 180)
            }
        case .splitPDF:
            TextField("Pages, e.g. 2-5 (empty = every page separate)", text: $text1)
                .textFieldStyle(.roundedBorder)
        case .signPDF:
            HStack {
                TextField("Your name / signature", text: $text1).textFieldStyle(.roundedBorder)
                TextField("Page", text: $number1).frame(width: 80).textFieldStyle(.roundedBorder)
            }
        case .redactPDF:
            TextField("Words to black out, comma separated", text: $text1).textFieldStyle(.roundedBorder)
        default:
            EmptyView()
        }
    }

    private func filePicker(multiple: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button(multiple ? "Choose Files…" : "Choose File…") {
                    files = Picker.files(extensions: tool.acceptedExtensions, multiple: multiple)
                }
                Text(files.isEmpty ? "or drop files here" :
                     files.map { "\($0.lastPathComponent) (\($0.sizeString))" }.joined(separator: ", "))
                    .foregroundStyle(.secondary).lineLimit(2)
            }
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6]))
                .foregroundStyle(dropTargeted ? Color.accentColor : .secondary)
                .frame(height: 64)
                .overlay(Text("Drop here").foregroundStyle(.secondary))
                .onDrop(of: [.fileURL], isTargeted: $dropTargeted) { providers in
                    for provider in providers {
                        _ = provider.loadObject(ofClass: URL.self) { url, _ in
                            if let url { DispatchQueue.main.async {
                                if multiple { files.append(url) } else { files = [url] }
                            } }
                        }
                    }
                    return true
                }
        }
    }

    private var folderPicker: some View {
        HStack {
            Button("Choose Folder…") { folder = Picker.folder() }
            Text(folder?.path ?? "No folder chosen").foregroundStyle(.secondary).lineLimit(1)
        }
    }

    private func runButton(_ title: String) -> some View {
        Button(title) { run() }.buttonStyle(.borderedProminent).disabled(busy)
    }

    private func finish(_ url: URL, _ label: String) {
        status = "\(label): \(url.path)"
        Output.reveal(url)
    }
    private func runSync(_ work: @escaping () throws -> String) {
        busy = true
        Task.detached {
            do { let msg = try work(); await MainActor.run { status = msg; busy = false } }
            catch { await MainActor.run { status = "⚠️ " + error.localizedDescription; busy = false } }
        }
    }

    private func run() {
        busy = true; status = ""; outputText = ""
        let tool = self.tool, files = self.files, folder = self.folder
        let text1 = self.text1, number1 = self.number1, number2 = self.number2
        let choice = self.choice, flag = self.flag
        Task {
            do {
                let message: String
                switch tool {
                case .compressVideo:
                    let out = try await VideoTools.compress(try first(files))
                    message = done(out, files.first)
                case .convertVideo:
                    let out = try await VideoTools.convert(try first(files), ext: choice.isEmpty ? "mp4" : choice)
                    message = done(out, files.first)
                case .trimVideo:
                    let out = try await VideoTools.trim(try first(files),
                        start: Double(number1) ?? 0, end: Double(number2) ?? 10)
                    message = done(out, files.first)
                case .videoToGIF:
                    message = done(try await VideoTools.gif(try first(files)), files.first)
                case .downloadVideo:
                    guard text1.hasPrefix("http") else { throw ToolError.message("Paste a valid link first.") }
                    message = done(try VideoTools.download(link: text1, audioOnly: flag), nil)
                case .removeBackground:
                    message = done(try ImageTools.removeBackground(try first(files)), files.first)
                case .resizeImage:
                    message = done(try ImageTools.resize(try first(files),
                        width: max(16, Int(number2) ?? 1200), ext: choice.isEmpty ? "png" : choice), files.first)
                case .blurFaces:
                    message = done(try ImageTools.blurFaces(try first(files)), files.first)
                case .removeMetadata:
                    message = done(try ImageTools.removeMetadata(try first(files)), files.first)
                case .beautifyScreenshot:
                    message = done(try ImageTools.beautify(try first(files)), files.first)
                case .mergePDF:
                    message = done(try PDFTools.merge(files), nil)
                case .splitPDF:
                    message = done(try PDFTools.split(try first(files), rangeText: text1), files.first)
                case .compressPDF:
                    message = done(try PDFTools.compress(try first(files)), files.first)
                case .signPDF:
                    guard !text1.isEmpty else { throw ToolError.message("Type your signature first.") }
                    message = done(try PDFTools.sign(try first(files), signature: text1,
                                                     pageNumber: max(1, Int(number1) ?? 1)), files.first)
                case .redactPDF:
                    let words = text1.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                    guard !words.isEmpty else { throw ToolError.message("Type words to redact.") }
                    message = done(try PDFTools.redact(try first(files), words: words), files.first)
                case .pdfToWord:
                    message = done(try PDFTools.toWord(try first(files)), files.first)
                case .transcribe:
                    let file = try first(files)
                    let text = try await TextAudioTools.transcribe(file)
                    outputText = text
                    message = done(try TextAudioTools.saveText(text,
                        name: file.deletingPathExtension().lastPathComponent + "-transcript"), nil)
                case .extractText:
                    let file = try first(files)
                    let text = try TextAudioTools.ocr(file)
                    outputText = text
                    message = done(try TextAudioTools.saveText(text,
                        name: file.deletingPathExtension().lastPathComponent + "-text"), nil)
                case .cleanAudio:
                    message = done(try TextAudioTools.cleanAudio(try first(files)), files.first)
                case .batchRename:
                    guard !files.isEmpty, !text1.isEmpty else {
                        throw ToolError.message("Choose files and type a pattern like Trip-{n:03}.")
                    }
                    outputText = try FileTools.batchRename(files: files, pattern: text1).joined(separator: "\n")
                    message = "Renamed in place. Details below."
                case .findDuplicates:
                    guard let folder else { throw ToolError.message("Choose a folder first.") }
                    let groups = try FileTools.findDuplicates(in: folder)
                    outputText = groups.isEmpty ? "No duplicates found. 🎉"
                        : groups.map { $0.joined(separator: "\n") }.joined(separator: "\n\n")
                    message = "\(groups.count) duplicate group(s) found. Nothing was deleted."
                case .qrCode:
                    var payload = text1
                    if text1.lowercased().hasPrefix("wifi:") {
                        let rest = String(text1.dropFirst(5))
                        let parts = rest.split(separator: "/", maxSplits: 1).map(String.init)
                        payload = CoreLogic.wifiQRPayload(ssid: parts.first ?? "",
                                                          password: parts.count > 1 ? parts[1] : "")
                    }
                    guard !payload.isEmpty else { throw ToolError.message("Type text or a link first.") }
                    message = done(try ImageTools.makeQR(text: payload), nil)
                case .storageExplorer:
                    guard let folder else { throw ToolError.message("Choose a folder first.") }
                    let rows = try FileTools.folderSizes(folder)
                    outputText = rows.map { "\(CoreLogic.humanBytes($0.bytes))\t\($0.name)" }
                        .joined(separator: "\n")
                    message = "Largest items in \(folder.lastPathComponent):"
                case .batteryHealth:
                    outputText = FileTools.batteryReport()
                    message = "Battery report:"
                case .recordAudio, .keepAwake:
                    message = ""
                }
                status = message
            } catch {
                status = "⚠️ " + error.localizedDescription
            }
            busy = false
        }
    }

    private func first(_ files: [URL]) throws -> URL {
        guard let f = files.first else { throw ToolError.message("Choose or drop a file first.") }
        return f
    }
    private func done(_ out: URL, _ original: URL?) -> String {
        Output.reveal(out)
        if let original {
            return "Done ✅ \(original.lastPathComponent) (\(original.sizeString)) → \(out.lastPathComponent) (\(out.sizeString))\n\(out.path)"
        }
        return "Done ✅ \(out.lastPathComponent) (\(out.sizeString))\n\(out.path)"
    }
}
