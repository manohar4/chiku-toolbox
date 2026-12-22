import SwiftUI
import AppKit
import ChikuCore

/// Scan-first cleanup UI: nothing is removed until the user selects items
/// and confirms; removal always goes to the Trash.
struct CleanupView: View {
    let tool: Tool
    @State private var items: [CleanupItem] = []
    @State private var selected: Set<UUID> = []
    @State private var folder: URL?
    @State private var appURL: URL?
    @State private var busy = false
    @State private var scanned = false
    @State private var status = ""
    @State private var statusIsError = false
    @State private var confirmTrash = false
    @State private var confirmEmpty = false
    @State private var diskInfo: (free: Int64, total: Int64)?

    private var selectedItems: [CleanupItem] { items.filter { selected.contains($0.id) } }
    private var selectedBytes: Int64 { selectedItems.reduce(0) { $0 + $1.bytes } }
    private var totalBytes: Int64 { items.reduce(0) { $0 + $1.bytes } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            scanControls
            if busy {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text("Scanning…").foregroundStyle(.secondary)
                }
            }
            if let diskInfo, tool == .diskBreakdown {
                diskBar(free: diskInfo.free, total: diskInfo.total)
            }
            if scanned && items.isEmpty && !busy {
                ContentUnavailableView("Nothing found", systemImage: "checkmark.circle",
                                       description: Text("This area is already clean."))
                    .frame(maxWidth: .infinity)
            }
            if !items.isEmpty {
                itemList
                actionBar
            }
            if !status.isEmpty {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: statusIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                        .foregroundStyle(statusIsError ? Color.orange : Color.green)
                    Text(status).font(.callout).textSelection(.enabled)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 10))
            }
        }
        .confirmationDialog("Move \(selectedItems.count) item(s) to Trash?",
                            isPresented: $confirmTrash, titleVisibility: .visible) {
            Button("Move to Trash (\(CoreLogic.humanBytes(selectedBytes)))", role: .destructive) {
                performTrash()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("They go to the Trash, so you can put them back until you empty it.")
        }
        .confirmationDialog("Empty the Trash permanently?",
                            isPresented: $confirmEmpty, titleVisibility: .visible) {
            Button("Empty Trash (\(CoreLogic.humanBytes(totalBytes)))", role: .destructive) {
                performEmpty()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently deletes everything in the Trash. It cannot be undone.")
        }
    }

    @ViewBuilder private var scanControls: some View {
        switch tool {
        case .largeOldFiles:
            HStack(spacing: 10) {
                Button("Choose Folder…") { folder = Picker.folder() }
                Text(folder?.path ?? "Default: your home folder")
                    .foregroundStyle(.secondary).lineLimit(1)
                Spacer()
                scanButton("Scan")
            }
            Text("Files over 100 MB, or untouched for a year. Nothing is deleted by scanning.")
                .font(.caption).foregroundStyle(.secondary)
        case .appUninstaller:
            HStack(spacing: 10) {
                Button("Choose App…") {
                    let panel = NSOpenPanel()
                    panel.directoryURL = URL(fileURLWithPath: "/Applications")
                    panel.allowedContentTypes = [.application]
                    panel.canChooseDirectories = false
                    if panel.runModal() == .OK { appURL = panel.url }
                }
                Text(appURL?.lastPathComponent ?? "No app chosen")
                    .foregroundStyle(.secondary)
                Spacer()
                scanButton("Find Leftovers")
            }
            Text("Quit the app first. Apple system apps can't be uninstalled.")
                .font(.caption).foregroundStyle(.secondary)
        case .loginItems:
            HStack {
                scanButton("List Login Items")
                Button("Open Login Items Settings") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
            Text("View only here — add or remove login items in System Settings, where macOS shows what each one is.")
                .font(.caption).foregroundStyle(.secondary)
        case .trashManager:
            HStack {
                scanButton("Check Trash")
                if !items.isEmpty {
                    Button("Empty Trash…", role: .destructive) { confirmEmpty = true }
                        .disabled(busy)
                }
            }
        default:
            scanButton("Scan")
        }
    }

    private func scanButton(_ title: String) -> some View {
        Button(title) { scan() }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
            .disabled(busy)
    }

    private var itemList: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("\(items.count) item(s) · \(CoreLogic.humanBytes(totalBytes))")
                    .font(.headline)
                Spacer()
                if tool != .loginItems && tool != .diskBreakdown && tool != .trashManager {
                    Button(selected.count == items.count ? "Select None" : "Select All") {
                        selected = selected.count == items.count ? [] : Set(items.map(\.id))
                    }
                    .buttonStyle(.borderless)
                }
            }
            .padding(.bottom, 8)
            ForEach(items) { item in
                HStack(spacing: 10) {
                    if tool != .loginItems && tool != .diskBreakdown && tool != .trashManager {
                        Toggle("", isOn: Binding(
                            get: { selected.contains(item.id) },
                            set: { on in
                                if on { selected.insert(item.id) } else { selected.remove(item.id) }
                            }))
                        .toggleStyle(.checkbox)
                        .labelsHidden()
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.label).lineLimit(1)
                        Text(item.detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                    if item.bytes > 0 {
                        Text(CoreLogic.humanBytes(item.bytes))
                            .font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    Button {
                        NSWorkspace.shared.activateFileViewerSelecting([item.url])
                    } label: {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless)
                    .help("Show in Finder")
                }
                .padding(.vertical, 7)
                Divider()
            }
        }
    }

    private var actionBar: some View {
        HStack {
            if tool != .loginItems && tool != .diskBreakdown && tool != .trashManager {
                Text(selected.isEmpty ? "Select items to move to Trash"
                     : "\(selectedItems.count) selected · \(CoreLogic.humanBytes(selectedBytes))")
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Move Selected to Trash…", role: .destructive) { confirmTrash = true }
                    .disabled(selected.isEmpty || busy)
            }
        }
    }

    private func diskBar(free: Int64, total: Int64) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if total > 0 {
                ProgressView(value: Double(max(0, total - free)), total: Double(total))
                Text("\(CoreLogic.humanBytes(free)) free of \(CoreLogic.humanBytes(total))")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func scan() {
        busy = true; status = ""; statusIsError = false; selected = []
        let tool = self.tool, folder = self.folder, appURL = self.appURL
        Task.detached(priority: .userInitiated) {
            do {
                var found: [CleanupItem] = []
                var disk: (free: Int64, total: Int64)?
                switch tool {
                case .largeOldFiles:
                    found = CleanupTools.scanLargeOld(in: folder ?? CleanupTools.home)
                case .cacheCleaner:
                    found = CleanupTools.scanCaches()
                case .appUninstaller:
                    guard let appURL else { throw ToolError.message("Choose an app first.") }
                    found = try CleanupTools.appLeftovers(appURL: appURL)
                case .loginItems:
                    found = CleanupTools.loginItems()
                case .trashManager:
                    found = CleanupTools.trashContents()
                case .diskBreakdown:
                    let result = CleanupTools.diskBreakdown()
                    found = result.rows
                    disk = (result.freeBytes, result.totalBytes)
                default:
                    break
                }
                let finalFound = found, finalDisk = disk
                await MainActor.run {
                    items = finalFound
                    diskInfo = finalDisk
                    scanned = true
                    busy = false
                }
            } catch {
                await MainActor.run {
                    status = error.localizedDescription
                    statusIsError = true
                    scanned = true
                    busy = false
                }
            }
        }
    }

    private func performTrash() {
        let urls = selectedItems.map(\.url)
        let isCache = tool == .cacheCleaner
        busy = true
        Task.detached(priority: .userInitiated) {
            let result = isCache ? CleanupTools.trashContents(of: urls)
                                 : CleanupTools.trash(urls)
            await MainActor.run {
                busy = false
                statusIsError = !result.failures.isEmpty
                status = "Moved \(result.moved) item(s) to Trash (\(CoreLogic.humanBytes(result.bytes)))."
                    + (result.failures.isEmpty ? "" : "\n" + result.failures.joined(separator: "\n"))
                selected = []
                scan()
            }
        }
    }

    private func performEmpty() {
        busy = true
        Task.detached(priority: .userInitiated) {
            do {
                try CleanupTools.emptyTrash()
                await MainActor.run {
                    busy = false
                    status = "Trash emptied."
                    statusIsError = false
                    items = []
                }
            } catch {
                await MainActor.run {
                    busy = false
                    status = error.localizedDescription
                    statusIsError = true
                }
            }
        }
    }
}
