import SwiftUI

struct ContentView: View {
    @State private var selected: Tool? = .compressVideo
    @State private var search = ""
    @FocusState private var searchFocused: Bool

    private var filtered: [Tool] {
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return Tool.allCases }
        return Tool.allCases.filter {
            $0.title.localizedCaseInsensitiveContains(query)
                || $0.subtitle.localizedCaseInsensitiveContains(query)
                || $0.category.rawValue.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selected) {
                ForEach(Category.allCases) { category in
                    let tools = filtered.filter { $0.category == category }
                    if !tools.isEmpty {
                        Section {
                            ForEach(tools) { tool in
                                Label(tool.title, systemImage: tool.icon)
                                    .tag(tool)
                                    .help(tool.subtitle)
                            }
                        } header: {
                            Text(category.rawValue)
                        }
                    }
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 210, ideal: 240, max: 300)
            .searchable(text: $search, prompt: "Search tools")
            .searchFocused($searchFocused)
            .overlay {
                if filtered.isEmpty {
                    ContentUnavailableView.search(text: search)
                }
            }
        } detail: {
            if let selected {
                ToolView(tool: selected).id(selected)
            } else {
                ContentUnavailableView("Pick a tool", systemImage: "wrench.and.screwdriver",
                                       description: Text("Choose one from the list on the left."))
            }
        }
        .frame(minWidth: 880, minHeight: 580)
        .background {
            // Cmd-F jumps to search, like every other Mac app.
            Button("") { searchFocused = true }
                .keyboardShortcut("f", modifiers: .command)
                .opacity(0)
        }
    }
}
