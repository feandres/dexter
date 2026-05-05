import SwiftUI

// MARK: - CommandPaletteView

struct CommandPaletteView: View {

    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var query        = ""
    @State private var selectedIndex = 0

    var results: [PaletteResult] { buildResults() }

    var body: some View {
        VStack(spacing: 0) {
            // Search bar
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)

                TextField("Search requests, collections, actions…", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15))
                    .onSubmit { execute() }

                if !query.isEmpty {
                    Button {
                        query = ""
                        selectedIndex = 0
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                Text("ESC")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .overlay(
                        RoundedRectangle(cornerRadius: 3)
                            .stroke(Color.secondary.opacity(0.4), lineWidth: 0.5)
                    )
            }
            .padding(14)

            Divider()

            // Results
            ScrollView {
                LazyVStack(spacing: 0) {
                    if results.isEmpty {
                        Text("No results for '\(query)'")
                            .foregroundStyle(.secondary)
                            .font(.callout)
                            .padding(20)
                    } else {
                        ForEach(Array(results.enumerated()), id: \.element.id) { index, result in
                            PaletteResultRow(
                                result: result,
                                isSelected: index == selectedIndex
                            )
                            .onTapGesture {
                                selectedIndex = index
                                execute()
                            }
                            .onHover { hovering in
                                if hovering { selectedIndex = index }
                            }
                        }
                    }
                }
            }
            .frame(maxHeight: 400)
        }
        .frame(width: 560)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(radius: 20, y: 8)
        .onKeyPress(.upArrow) {
            selectedIndex = max(0, selectedIndex - 1)
            return .handled
        }
        .onKeyPress(.downArrow) {
            selectedIndex = min(results.count - 1, selectedIndex + 1)
            return .handled
        }
        .onKeyPress(.escape) {
            dismiss()
            return .handled
        }
        .onChange(of: query) {
            selectedIndex = 0
        }
    }

    // MARK: - Build results

    private func buildResults() -> [PaletteResult] {
        var items: [PaletteResult] = []
        let q = query.lowercased()

        // Requests from collections
        for collection in appState.collections {
            for request in collection.allRequests {
                if q.isEmpty
                    || request.name.lowercased().contains(q)
                    || request.urlString.lowercased().contains(q) {
                    items.append(PaletteResult(
                        icon:     "arrow.up.arrow.down.circle",
                        title:    request.name,
                        subtitle: "\(request.method.rawValue)  \(request.urlString)",
                        category: collection.name,
                        action: {
                            appState.openRequest(request)
                            dismiss()
                        }
                    ))
                }
            }
        }

        // Actions
        let actions: [(String, String, String, () -> Void)] = [
            ("plus.circle",       "New Request",    "Action", { appState.newTab(); dismiss() }),
            ("folder.badge.plus", "New Collection", "Action", {
                appState.addCollection(named: "New Collection"); dismiss()
            }),
        ]

        for (icon, title, cat, action) in actions {
            if q.isEmpty || title.lowercased().contains(q) {
                items.append(PaletteResult(
                    icon: icon, title: title,
                    subtitle: "", category: cat,
                    action: action
                ))
            }
        }

        return items
    }

    private func execute() {
        guard results.indices.contains(selectedIndex) else { return }
        results[selectedIndex].action()
    }
}

// MARK: - PaletteResult

struct PaletteResult: Identifiable {
    let id       = UUID()
    let icon:     String
    let title:    String
    let subtitle: String
    let category: String
    let action:   () -> Void
}

// MARK: - PaletteResultRow

struct PaletteResultRow: View {

    let result:     PaletteResult
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: result.icon)
                .frame(width: 18)
                .foregroundStyle(.secondary)
                .font(.system(size: 14))

            VStack(alignment: .leading, spacing: 2) {
                Text(result.title)
                    .font(.system(size: 13))
                if !result.subtitle.isEmpty {
                    Text(result.subtitle)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            Text(result.category)
                .font(.caption)
                .foregroundStyle(.tertiary)

            Image(systemName: "arrow.turn.down.left")
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
                .opacity(isSelected ? 1 : 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(isSelected ? Color.accentColor.opacity(0.12) : Color.clear)
    }
}
