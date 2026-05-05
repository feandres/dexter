import SwiftUI

// MARK: - EditorPane
// Painel direito: tab bar no topo + editor da aba selecionada.

struct EditorPane: View {

    @Environment(AppState.self) private var appState

    var body: some View {
        VStack(spacing: 0) {
            TabBarView()
            Divider()

            if let tab = appState.selectedTab {
                RequestEditorView(tabID: tab.id)
                    .id(tab.id) // recria a view ao trocar de aba
            } else {
                EmptyEditorView()
            }
        }
    }
}

// MARK: - TabBarView

struct TabBarView: View {

    @Environment(AppState.self) private var appState

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 1) {
                ForEach(appState.tabs) { tab in
                    TabItemView(tab: tab)
                }

                // New tab button
                Button {
                    appState.newTab()
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 11))
                        .frame(width: 28, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("New Tab (⌘T)")
            }
            .padding(.horizontal, 4)
        }
        .frame(height: 36)
        .background(.bar)
    }
}

// MARK: - TabItemView

struct TabItemView: View {

    @Environment(AppState.self) private var appState
    let tab: RequestTab

    private var isSelected: Bool { appState.selectedTabID == tab.id }

    var body: some View {
        HStack(spacing: 5) {
            // Indicador de não salvo
            if tab.isDirty {
                Circle()
                    .fill(.orange)
                    .frame(width: 5, height: 5)
            } else if tab.isLoading {
                ProgressView()
                    .scaleEffect(0.5)
                    .frame(width: 10, height: 10)
            }

            MethodBadge(method: tab.request.method, compact: true)

            Text(tab.title)
                .font(.system(size: 12))
                .lineLimit(1)
                .frame(maxWidth: 140)

            // Close button
            Button {
                appState.closeTab(id: tab.id)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .medium))
                    .frame(width: 14, height: 14)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .opacity(isSelected ? 1 : 0)
        }
        .padding(.horizontal, 10)
        .frame(height: 34)
        .background(
            isSelected
                ? Color(nsColor: .controlBackgroundColor)
                : Color.clear
        )
        .overlay(alignment: .bottom) {
            if isSelected {
                Rectangle()
                    .fill(Color.accentColor)
                    .frame(height: 2)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { appState.selectedTabID = tab.id }
    }
}

// MARK: - EmptyEditorView

struct EmptyEditorView: View {

    @Environment(AppState.self) private var appState

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "network")
                .font(.system(size: 44))
                .foregroundStyle(.quaternary)

            Text("No request open")
                .font(.title3)
                .foregroundStyle(.secondary)

            Text("Press ⌘T to open a new tab")
                .font(.callout)
                .foregroundStyle(.tertiary)

            Button("New Request") {
                appState.newTab()
            }
            .keyboardShortcut("t", modifiers: .command)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
