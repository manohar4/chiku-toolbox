import SwiftUI

struct ContentView: View {
    @State private var selected: Tool? = .compressVideo
    @State private var search = ""

    private var filtered: [Tool] {
        search.isEmpty ? Tool.allCases
            : Tool.allCases.filter { $0.title.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selected) {
                ForEach(Category.allCases) { category in
                    let tools = filtered.filter { $0.category == category }
                    if !tools.isEmpty {
                        Section {
                            ForEach(tools) { tool in
                                Label(tool.title, systemImage: tool.icon).tag(tool)
                            }
                        } header: {
                            Label(category.rawValue, systemImage: category.icon)
                        }
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 220, ideal: 250)
            .searchable(text: $search, prompt: "Search tools")
        } detail: {
            if let selected {
                ToolView(tool: selected).id(selected)
            } else {
                Text("Pick a tool").foregroundStyle(.secondary)
            }
        }
        .frame(minWidth: 860, minHeight: 560)
    }
}
