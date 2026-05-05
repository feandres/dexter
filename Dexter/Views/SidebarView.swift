import SwiftUI

// MARK: - SidebarView

struct SidebarView: View {

    @Environment(AppState.self) private var appState
    @State private var searchText          = ""
    @State private var isAddingCollection  = false

    var body: some View {
        List(selection: Binding(
            get: { appState.selectedTabID },
            set: { _ in }
        )) {
            // Collections section
            Section {
                ForEach(filteredCollections) { collection in
                    CollectionRowView(collection: collection)
                }
            } header: {
                HStack {
                    Text("Collections")
                    Spacer()
                    Button {
                        isAddingCollection = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("New Collection")
                }
            }

            // History section
            if !appState.recentHistory.isEmpty {
                Section("History") {
                    ForEach(appState.recentHistory.prefix(20)) { entry in
                        HistoryRowView(entry: entry)
                            .onTapGesture {
                                appState.openRequest(entry.request)
                            }
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .searchable(text: $searchText, prompt: "Search")
        .navigationTitle("Dexter")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                EnvironmentPickerView()
            }
        }
        .sheet(isPresented: $isAddingCollection) {
            NewCollectionSheet(isPresented: $isAddingCollection)
                .environment(appState)
        }
    }

    private var filteredCollections: [Collection] {
        guard !searchText.isEmpty else { return appState.collections }
        return appState.collections.filter {
            $0.name.localizedCaseInsensitiveContains(searchText)
        }
    }
}

// MARK: - CollectionRowView

struct CollectionRowView: View {

    @Environment(AppState.self) private var appState
    let collection: Collection
    @State private var isExpanded      = true
    @State private var isAddingRequest = false
    @State private var newRequestName  = ""

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            ForEach(collection.items) { item in
                CollectionItemView(item: item, collectionID: collection.id)
            }

            // Add request inline
            if isAddingRequest {
                HStack {
                    Image(systemName: "arrow.up.arrow.down.circle")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    TextField("Request name", text: $newRequestName)
                        .font(.caption)
                        .onSubmit { submitNewRequest() }
                    Button("Cancel") { cancelNewRequest() }
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .buttonStyle(.plain)
                }
                .padding(.leading, 4)
            }
        } label: {
            Label(collection.name, systemImage: "folder")
                .badge(collection.requestCount)
        }
        .contextMenu {
            Button("New Request") { isAddingRequest = true }
            Button("New Folder") {
                var col = collection
                col.addFolder(named: "New Folder")
            }
            Divider()
            Button("Delete Collection", role: .destructive) {
                appState.deleteCollection(id: collection.id)
            }
        }
    }

    private func submitNewRequest() {
        let name = newRequestName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { cancelNewRequest(); return }
        let request = Request(name: name)
        appState.addRequest(request, toCollection: collection.id)
        appState.openRequest(request)
        cancelNewRequest()
    }

    private func cancelNewRequest() {
        newRequestName  = ""
        isAddingRequest = false
    }
}

// MARK: - CollectionItemView

struct CollectionItemView: View {

    @Environment(AppState.self) private var appState
    let item: CollectionItem
    let collectionID: UUID

    var body: some View {
        switch item {
        case .request(let request):
            RequestRowView(request: request)
                .onTapGesture { appState.openRequest(request) }
                .contextMenu {
                    Button("Open in New Tab") { appState.newTab(with: request) }
                    Divider()
                    Button("Delete", role: .destructive) {
                        appState.deleteRequest(request.id, fromCollection: collectionID)
                    }
                }

        case .folder(let folder):
            DisclosureGroup {
                ForEach(folder.children) { child in
                    CollectionItemView(item: child, collectionID: collectionID)
                }
            } label: {
                Label(folder.name, systemImage: "folder")
                    .font(.callout)
            }
        }
    }
}

// MARK: - RequestRowView

struct RequestRowView: View {

    let request: Request

    var body: some View {
        HStack(spacing: 6) {
            MethodBadge(method: request.method)
            Text(request.shortTitle)
                .font(.callout)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer()
        }
        .padding(.vertical, 1)
    }
}

// MARK: - HistoryRowView

struct HistoryRowView: View {

    let entry: HistoryEntry

    var body: some View {
        HStack(spacing: 6) {
            Text("\(entry.statusCode)")
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(entry.isError ? .red : .green)
                .frame(width: 28, alignment: .leading)

            MethodBadge(method: entry.method, compact: true)

            Text(entry.urlString)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)

            Spacer()

            Text(entry.durationLabel)
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 1)
    }
}

// MARK: - EnvironmentPickerView

struct EnvironmentPickerView: View {

    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState

        Picker("", selection: $state.activeEnvironmentID) {
            Text("No Environment").tag(UUID?.none)
            ForEach(appState.environments) { env in
                Text(env.name).tag(Optional(env.id))
            }
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .help("Active environment")
    }
}

// MARK: - NewCollectionSheet

struct NewCollectionSheet: View {

    @Environment(AppState.self) private var appState
    @Binding var isPresented: Bool
    @State private var name = ""

    var body: some View {
        VStack(spacing: 20) {
            Text("New Collection")
                .font(.headline)

            TextField("Collection name", text: $name)
                .textFieldStyle(.roundedBorder)
                .frame(width: 280)
                .onSubmit { submit() }

            HStack(spacing: 12) {
                Button("Cancel") { isPresented = false }
                    .keyboardShortcut(.cancelAction)
                Button("Create") { submit() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(28)
    }

    private func submit() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        appState.addCollection(named: trimmed)
        isPresented = false
    }
}

// MARK: - MethodBadge

struct MethodBadge: View {

    let method: HTTPMethod
    var compact = false

    var body: some View {
        Text(method.rawValue)
            .font(.system(size: compact ? 9 : 10, weight: .semibold, design: .monospaced))
            .foregroundStyle(color)
            .padding(.horizontal, compact ? 4 : 5)
            .padding(.vertical, 1)
            .background(color.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 3))
    }

    private var color: Color {
        switch method {
        case .GET:     return .blue
        case .POST:    return .green
        case .PUT:     return .orange
        case .PATCH:   return .purple
        case .DELETE:  return .red
        case .HEAD:    return .gray
        case .OPTIONS: return .gray
        }
    }
}
