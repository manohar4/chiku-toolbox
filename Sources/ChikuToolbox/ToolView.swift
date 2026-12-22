import SwiftUI
import AppKit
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
    @State private var statusIsError = false
    @State private var lastOutput: URL?
    @State private var outputText = ""
    @State private var busy = false
    @State private var dropTargeted = false
    @EnvironmentObject private var recorder: AudioRecorder
    @EnvironmentObject private var keepAwake: KeepAwake

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                controls
                    .disabled(busy)
                if busy {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        Text("Working…").foregroundStyle(.secondary)
                    }
                }
                if !status.isEmpty {
                    statusCard
                }
                if !outputText.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Result").font(.headline)
                            Spacer()
                            Button("Copy") {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(outputText, forType: .string)
                            }
                            .buttonStyle(.borderless)
                        }
                        TextEditor(text: $outputText).font(.body.monospaced())
                            .frame(minHeight: 220)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(.quaternary))
                    }
                }
                Text("Results go to ~/Downloads/ChikuToolbox/. Originals are never changed, except Batch Rename, which renames in place.")
                    .font(.caption).foregroundStyle(.tertiary)
            }
            .padding(28)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle(tool.title)
        .onAppear { applyDefaults() }
        .onDrop(of: [.fileURL], isTargeted: $dropTargeted) { providers in
            handleDrop(providers)
        }
        .overlay {
            if dropTargeted {
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(Color.accentColor, lineWidth: 2)
                    .padding(10)
                    .allowsHitTesting(false)
            }
        }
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

    private var statusCard: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: statusIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(statusIsError ? Color.orange : Color.green)
            Text(status).font(.callout).textSelection(.enabled)
            Spacer()
            if let lastOutput, !statusIsError {
                Button("Show in Finder") { Output.reveal(lastOutput) }
                    .buttonStyle(.borderless)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 10))
    }

    private func applyDefaults() {
        choice = defaultChoice
        switch tool {
        case .trimVideo: number1 = "0"; number2 = "10"
        case .resizeImage: number2 = "1200"
        case .signPDF: number1 = "1"
        case .keepAwake: number1 = "30"
        default: break
        }
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        let multiple = tool == .mergePDF || tool == .batchRename
        for provider in providers {
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                guard let url else { return }
                DispatchQueue.main.async {
                    var isDir: ObjCBool = false
                    FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
                    if isDir.boolValue {
                        folder = url
                    } else if multiple {
                        if !files.contains(url) { files.append(url) }
                    } else {
                        files = [url]
                    }
                }
            }
        }
        return true
    }

    private var defaultChoice: String {
        switch tool {
        case .convertVideo: return "mp4"
        case .resizeImage: return "png"
        default: return ""
        }
    }

    @ViewBuilder private var controls: some View {
        if tool.category == .cleanup {
            CleanupView(tool: tool)
        } else {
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
                        runSync {
                            let value = try ImageTools.readQR(f)
                            Task { @MainActor in outputText = value }
                            return "QR contents shown below."
                        }
                    }
                }
            }
            Text("Wi-Fi QR: type ssid/password as  wifi:YourSSID/YourPassword").font(.caption).foregroundStyle(.secondary)
        case .recordAudio:
            if recorder.isRecording {
                Label("Recording…", systemImage: "record.circle.fill")
                    .foregroundStyle(.red)
                Button("Stop Recording", role: .destructive) {
                    if let url = recorder.stop() { finish(url, "Saved recording") }
                }
            } else {
                Button("Start Recording") {
                    do { try recorder.start(); status = "Recording… speak now."; statusIsError = false }
                    catch { status = error.localizedDescription; statusIsError = true }
                }
            }
        case .keepAwake:
            HStack {
                LabeledContent("Minutes") {
                    TextField("30", text: $number1).frame(width: 70).textFieldStyle(.roundedBorder)
                }
                Button("Keep Awake") {
                    let mins = max(1, Int(number1) ?? 30)
                    keepAwake.start(minutes: mins)
                    status = "Mac will stay awake for \(mins) minutes."
                    statusIsError = false
                }
                Button("Stop") { keepAwake.stop(); status = "Keep Awake stopped."; statusIsError = false }
                    .disabled(keepAwake.activeUntil == nil)
            }
            if let until = keepAwake.activeUntil {
                Label("Staying awake until \(until.formatted(date: .omitted, time: .shortened))",
                      systemImage: "cup.and.saucer.fill")
                    .foregroundStyle(.secondary)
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
    }

    @ViewBuilder private var toolOptions: some View {
        switch tool {
        case .trimVideo:
            HStack(spacing: 16) {
                LabeledContent("Start (sec)") {
                    TextField("0", text: $number1).frame(width: 80).textFieldStyle(.roundedBorder)
                }
                LabeledContent("End (sec)") {
                    TextField("10", text: $number2).frame(width: 80).textFieldStyle(.roundedBorder)
                }
            }
        case .convertVideo:
            Picker("Format", selection: $choice) {
                Text("MP4").tag("mp4"); Text("MOV").tag("mov"); Text("M4V").tag("m4v")
            }.pickerStyle(.segmented).frame(width: 260)
        case .resizeImage:
            HStack(spacing: 16) {
                LabeledContent("Width (px)") {
                    TextField("1200", text: $number2).frame(width: 90).textFieldStyle(.roundedBorder)
                }
                Picker("Format", selection: $choice) {
                    Text("PNG").tag("png"); Text("JPEG").tag("jpg")
                }.pickerStyle(.segmented).frame(width: 180)
            }
        case .splitPDF:
            TextField("Pages, e.g. 2-5 (empty = every page separate)", text: $text1)
                .textFieldStyle(.roundedBorder)
        case .signPDF:
            HStack(spacing: 16) {
                TextField("Your name / signature", text: $text1).textFieldStyle(.roundedBorder)
                LabeledContent("Page") {
                    TextField("1", text: $number1).frame(width: 60).textFieldStyle(.roundedBorder)
                }
            }
        case .redactPDF:
            TextField("Words to black out, comma separated", text: $text1).textFieldStyle(.roundedBorder)
        default:
            EmptyView()
        }
    }

    private func filePicker(multiple: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if files.isEmpty {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6]))
                    .foregroundStyle(dropTargeted ? Color.accentColor : Color.secondary.opacity(0.5))
                    .frame(height: 92)
                    .overlay {
                        VStack(spacing: 6) {
                            Image(systemName: "arrow.down.doc")
                                .font(.title3).foregroundStyle(.secondary)
                            Text(multiple ? "Drop files here" : "Drop a file here")
                                .foregroundStyle(.secondary)
                            Button(multiple ? "Choose Files…" : "Choose File…") {
                                files = Picker.files(extensions: tool.acceptedExtensions, multiple: multiple)
                            }
                        }
                    }
            } else {
                ForEach(files, id: \.self) { file in
                    HStack(spacing: 8) {
                        Image(systemName: "doc").foregroundStyle(.secondary)
                        Text(file.lastPathComponent).lineLimit(1)
                        Text(file.sizeString).foregroundStyle(.secondary).font(.caption)
                        Spacer()
                        Button {
                            files.removeAll { $0 == file }
                        } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                        .help("Remove")
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 8))
                }
                HStack {
                    Button(multiple ? "Add More…" : "Choose a Different File…") {
                        let picked = Picker.files(extensions: tool.acceptedExtensions, multiple: multiple)
                        if multiple { files += picked.filter { !files.contains($0) } }
                        else if !picked.isEmpty { files = picked }
                    }
                    if multiple && files.count > 1 {
                        Button("Clear All") { files = [] }
                    }
                }
            }
        }
    }

    private var folderPicker: some View {
        HStack(spacing: 10) {
            Button("Choose Folder…") { folder = Picker.folder() }
            if let folder {
                Label(folder.lastPathComponent, systemImage: "folder")
                    .lineLimit(1).help(folder.path)
            } else {
                Text("No folder chosen — or drop one anywhere in this window")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func runButton(_ title: String) -> some View {
        Button(title) { run() }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
            .disabled(busy)
    }

    private func finish(_ url: URL, _ label: String) {
        status = "\(label): \(url.lastPathComponent)"
        statusIsError = false
        lastOutput = url
    }
    private func runSync(_ work: @escaping () throws -> String) {
        busy = true
        Task.detached {
            do { let msg = try work(); await MainActor.run { status = msg; statusIsError = false; busy = false } }
            catch { await MainActor.run { status = error.localizedDescription; statusIsError = true; busy = false } }
        }
    }

    private func run() {
        busy = true; status = ""; statusIsError = false; outputText = ""; lastOutput = nil
        let tool = self.tool, files = self.files, folder = self.folder
        let text1 = self.text1, number1 = self.number1, number2 = self.number2
        let choice = self.choice, flag = self.flag
        // Detached: heavy file work must not freeze the window.
        Task.detached(priority: .userInitiated) {
            var producedText = ""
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
                    producedText = text
                    message = done(try TextAudioTools.saveText(text,
                        name: file.deletingPathExtension().lastPathComponent + "-transcript"), nil)
                case .extractText:
                    let file = try first(files)
                    let text = try TextAudioTools.ocr(file)
                    producedText = text
                    message = done(try TextAudioTools.saveText(text,
                        name: file.deletingPathExtension().lastPathComponent + "-text"), nil)
                case .cleanAudio:
                    message = done(try TextAudioTools.cleanAudio(try first(files)), files.first)
                case .batchRename:
                    guard !files.isEmpty, !text1.isEmpty else {
                        throw ToolError.message("Choose files and type a pattern like Trip-{n:03}.")
                    }
                    producedText = try FileTools.batchRename(files: files, pattern: text1).joined(separator: "\n")
                    message = "Renamed in place. Details below."
                case .findDuplicates:
                    guard let folder else { throw ToolError.message("Choose a folder first.") }
                    let groups = try FileTools.findDuplicates(in: folder)
                    producedText = groups.isEmpty ? "No duplicates found. 🎉"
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
                    producedText = rows.map { "\(CoreLogic.humanBytes($0.bytes))\t\($0.name)" }
                        .joined(separator: "\n")
                    message = "Largest items in \(folder.lastPathComponent):"
                case .batteryHealth:
                    producedText = FileTools.batteryReport()
                    message = "Battery report:"
                case .recordAudio, .keepAwake,
                     .largeOldFiles, .cacheCleaner, .appUninstaller,
                     .loginItems, .trashManager, .diskBreakdown:
                    message = ""
                }
                await MainActor.run {
                    outputText = producedText
                    status = message
                    statusIsError = false
                    busy = false
                }
            } catch {
                await MainActor.run {
                    status = error.localizedDescription
                    statusIsError = true
                    busy = false
                }
            }
        }
    }

    private func first(_ files: [URL]) throws -> URL {
        guard let f = files.first else { throw ToolError.message("Choose or drop a file first.") }
        return f
    }
    private func done(_ out: URL, _ original: URL?) -> String {
        Task { @MainActor in lastOutput = out }
        if let original {
            return "\(original.lastPathComponent) (\(original.sizeString)) → \(out.lastPathComponent) (\(out.sizeString))"
        }
        return "\(out.lastPathComponent) (\(out.sizeString))"
    }
}
