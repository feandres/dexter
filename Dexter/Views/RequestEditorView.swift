import SwiftUI

// MARK: - RequestEditorView

struct RequestEditorView: View {

    @Environment(AppState.self) private var appState
    let tabID: UUID

    private var tabIndex: Int? {
        appState.tabs.firstIndex { $0.id == tabID }
    }

    var body: some View {
        if let index = tabIndex {
            VSplitView {
                VStack(spacing: 0) {
                    URLBarView(tabID: tabID)
                    Divider()
                    RequestSectionsView(tabID: tabID)
                }
                .frame(minHeight: 240)

                ResponseViewerView(tab: appState.tabs[index])
                    .frame(minHeight: 160)
            }
        }
    }
}

// MARK: - URLBarView

struct URLBarView: View {

    @Environment(AppState.self) private var appState
    let tabID: UUID

    private var tabIndex: Int? {
        appState.tabs.firstIndex { $0.id == tabID }
    }

    var body: some View {
        HStack(spacing: 8) {
            if let i = tabIndex {
                Picker("", selection: Binding(
                    get: { appState.tabs[i].request.method },
                    set: {
                        appState.tabs[i].request.method = $0
                        appState.tabs[i].isDirty = true
                    }
                )) {
                    ForEach(HTTPMethod.allCases, id: \.self) { m in
                        Text(m.rawValue).tag(m)
                    }
                }
                .pickerStyle(.menu)
                .frame(width: 86)
                .labelsHidden()

                TextField("https://api.example.com/endpoint", text: Binding(
                    get: { appState.tabs[i].request.urlString },
                    set: {
                        appState.tabs[i].request.urlString = $0
                        appState.tabs[i].isDirty = true
                    }
                ))
                .font(.system(size: 13, design: .monospaced))
                .textFieldStyle(.plain)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color(nsColor: .separatorColor), lineWidth: 0.5)
                )
                .onSubmit { send(index: i) }

                Button {
                    send(index: i)
                } label: {
                    if appState.tabs[i].isLoading {
                        ProgressView()
                            .scaleEffect(0.7)
                            .frame(width: 56)
                    } else {
                        Text("Send")
                            .frame(width: 56)
                    }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(
                    appState.tabs[i].isLoading ||
                    !appState.tabs[i].request.hasValidURL
                )
                .help("Send Request (⌘↩)")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func send(index: Int) {
        Task { await appState.sendRequest(tabID: tabID) }
    }
}

// MARK: - RequestSectionsView

struct RequestSectionsView: View {

    @Environment(AppState.self) private var appState
    let tabID: UUID
    @State private var selectedSection: RequestSection = .params

    enum RequestSection: String, CaseIterable {
        case params  = "Params"
        case headers = "Headers"
        case body    = "Body"
        case auth    = "Auth"
        case scripts = "Scripts"
    }

    private var tabIndex: Int? {
        appState.tabs.firstIndex { $0.id == tabID }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(RequestSection.allCases, id: \.self) { section in
                    Button {
                        selectedSection = section
                    } label: {
                        Text(section.rawValue)
                            .font(.system(size: 12))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .foregroundStyle(
                                selectedSection == section
                                    ? Color.accentColor
                                    : Color.secondary
                            )
                            .overlay(alignment: .bottom) {
                                if selectedSection == section {
                                    Rectangle()
                                        .fill(Color.accentColor)
                                        .frame(height: 1.5)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
            .background(.bar)

            Divider()

            if let i = tabIndex {
                Group {
                    switch selectedSection {
                    case .params:
                        KeyValueEditorView(
                            title: "Query Params",
                            pairs: Binding(
                                get: { appState.tabs[i].request.queryParams },
                                set: {
                                    appState.tabs[i].request.queryParams = $0
                                    appState.tabs[i].isDirty = true
                                }
                            )
                        )
                    case .headers:
                        KeyValueEditorView(
                            title: "Headers",
                            pairs: Binding(
                                get: { appState.tabs[i].request.headers },
                                set: {
                                    appState.tabs[i].request.headers = $0
                                    appState.tabs[i].isDirty = true
                                }
                            )
                        )
                    case .body:
                        BodyEditorView(
                            requestBody: Binding(
                                get: { appState.tabs[i].request.body },
                                set: {
                                    appState.tabs[i].request.body = $0
                                    appState.tabs[i].isDirty = true
                                }
                            ),
                            methodAllowsBody: appState.tabs[i].request.method.allowsBody
                        )
                    case .auth:
                        AuthEditorView(
                            requestID: appState.tabs[i].request.id,
                            auth: Binding(
                                get: { appState.tabs[i].request.auth },
                                set: { appState.tabs[i].request.auth = $0 }
                            )
                        )
                    case .scripts:
                        ScriptEditorView(
                            preScript: Binding(
                                get: { appState.tabs[i].request.preRequestScript ?? "" },
                                set: {
                                    appState.tabs[i].request.preRequestScript = $0.isEmpty ? nil : $0
                                }
                            ),
                            postScript: Binding(
                                get: { appState.tabs[i].request.postResponseScript ?? "" },
                                set: {
                                    appState.tabs[i].request.postResponseScript = $0.isEmpty ? nil : $0
                                }
                            )
                        )
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

// MARK: - KeyValueEditorView

struct KeyValueEditorView: View {

    let title: String
    @Binding var pairs: [KeyValuePair]
    var suggestions: [String] = []

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach($pairs) { $pair in
                    HStack(spacing: 8) {
                        Toggle("", isOn: $pair.enabled)
                            .labelsHidden()
                            .toggleStyle(.checkbox)
                            .frame(width: 16)

                        TextField("Key", text: $pair.key)
                            .font(.system(size: 12, design: .monospaced))
                            .frame(maxWidth: .infinity)
                            .opacity(pair.enabled ? 1 : 0.4)

                        Text(":")
                            .foregroundStyle(.tertiary)
                            .font(.caption)

                        TextField("Value", text: $pair.value)
                            .font(.system(size: 12, design: .monospaced))
                            .frame(maxWidth: .infinity)
                            .opacity(pair.enabled ? 1 : 0.4)

                        Button {
                            pairs.removeAll { $0.id == pair.id }
                        } label: {
                            Image(systemName: "minus.circle")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .frame(width: 20)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)

                    Divider()
                }

                Button {
                    pairs.append(KeyValuePair())
                } label: {
                    Label("Add", systemImage: "plus")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.accentColor)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

// MARK: - BodyEditorView
// Renomeado o binding para "requestBody" para evitar conflito com "body" do SwiftUI.

struct BodyEditorView: View {

    @Binding var requestBody: RequestBody
    let methodAllowsBody: Bool

    var body: some View {
        VStack(spacing: 0) {
            // Type picker
            HStack(spacing: 2) {
                ForEach(BodyType.allCases, id: \.self) { type in
                    Button {
                        requestBody.type = type
                    } label: {
                        Text(type.displayName)
                            .font(.system(size: 11))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                requestBody.type == type
                                    ? Color.accentColor.opacity(0.15)
                                    : Color.clear
                            )
                            .foregroundStyle(
                                requestBody.type == type
                                    ? Color.accentColor
                                    : Color.secondary
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                if requestBody.type == .json {
                    Button("Beautify") {
                        requestBody.raw = requestBody.prettyJSON
                    }
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .buttonStyle(.plain)
                    .padding(.trailing, 8)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(.bar)

            Divider()

            if !methodAllowsBody {
                Text("This method does not support a body.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                bodyContent
            }
        }
    }

    // Extraído como computed property separada para não conflitar com "body" do SwiftUI
    @ViewBuilder
    private var bodyContent: some View {
        switch requestBody.type {
        case .none:
            Text("This request has no body.")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .json, .raw:
            VStack(spacing: 0) {
                if requestBody.type == .json && !requestBody.raw.isEmpty {
                    HStack {
                        Spacer()
                        Image(systemName: requestBody.isValidJSON
                              ? "checkmark.circle"
                              : "exclamationmark.triangle")
                            .foregroundStyle(requestBody.isValidJSON ? .green : .orange)
                            .font(.caption)
                        Text(requestBody.isValidJSON ? "Valid JSON" : "Invalid JSON")
                            .font(.caption2)
                            .foregroundStyle(requestBody.isValidJSON ? .green : .orange)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    Divider()
                }

                TextEditor(text: Binding(
                    get: { requestBody.raw },
                    set: { requestBody.raw = $0 }
                ))
                .font(.system(size: 12, design: .monospaced))
                .padding(8)
            }

        case .formData, .urlEncoded:
            KeyValueEditorView(
                title: "Fields",
                pairs: Binding(
                    get: { requestBody.formFields },
                    set: { requestBody.formFields = $0 }
                )
            )
        }
    }
}

// MARK: - AuthEditorView

struct AuthEditorView: View {

    let requestID: UUID
    @Binding var auth: AuthConfig
    @State private var secretInput = ""

    var body: some View {
        Form {
            Picker("Type", selection: $auth.type) {
                ForEach(AuthType.allCases, id: \.self) { type in
                    Text(type.displayName).tag(type)
                }
            }

            switch auth.type {
            case .none:
                Text("No authentication")
                    .foregroundStyle(.secondary)

            case .bearer:
                SecureField("Bearer Token", text: $secretInput)
                Button("Save to Keychain") { saveToken() }

            case .basic:
                TextField("Username", text: Binding(
                    get: { auth.metadata["username"] ?? "" },
                    set: { auth.metadata["username"] = $0 }
                ))
                SecureField("Password", text: $secretInput)
                Button("Save to Keychain") { saveToken() }

            case .apiKey:
                TextField("Header Name", text: Binding(
                    get: { auth.metadata["headerName"] ?? "X-API-Key" },
                    set: { auth.metadata["headerName"] = $0 }
                ))
                SecureField("API Key", text: $secretInput)
                Button("Save to Keychain") { saveToken() }
            }
        }
        .formStyle(.grouped)
        .onAppear {
            if let ref = auth.keychainRef {
                secretInput = KeychainService.shared.load(key: ref) ?? ""
            }
        }
    }

    private func saveToken() {
        let ref = KeychainService.shared.keychainRef(for: requestID, authType: auth.type)
        KeychainService.shared.save(secretInput, for: ref)
        auth.keychainRef = ref
    }
}

// MARK: - ScriptEditorView

struct ScriptEditorView: View {

    @Binding var preScript: String
    @Binding var postScript: String
    @State private var selected: ScriptTab = .pre

    enum ScriptTab: String, CaseIterable {
        case pre  = "Pre-request"
        case post = "Post-response"
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $selected) {
                ForEach(ScriptTab.allCases, id: \.self) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding(8)

            Divider()

            TextEditor(text: selected == .pre ? $preScript : $postScript)
                .font(.system(size: 12, design: .monospaced))
                .padding(8)
        }
    }
}
