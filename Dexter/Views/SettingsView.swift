import SwiftUI

// MARK: - SettingsView

struct SettingsView: View {

    @Environment(AppState.self) private var appState

    var body: some View {
        TabView {
            GeneralSettingsView()
                .tabItem { Label("General", systemImage: "gear") }

            EnvironmentsSettingsView()
                .tabItem { Label("Environments", systemImage: "server.rack") }
        }
        .frame(width: 500, height: 340)
    }
}

// MARK: - GeneralSettingsView

struct GeneralSettingsView: View {

    @AppStorage("requestTimeout") private var timeout: Double = 30

    var body: some View {
        Form {
            Section("Network") {
                HStack {
                    Text("Request timeout")
                    Spacer()
                    Slider(value: $timeout, in: 5...120, step: 5)
                        .frame(width: 160)
                    Text("\(Int(timeout))s")
                        .frame(width: 32, alignment: .trailing)
                        .foregroundStyle(.secondary)
                }
            }

            Section("History") {
                Button("Clear History", role: .destructive) {
                    Task { await AppState().clearHistory() }
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}

// MARK: - EnvironmentsSettingsView

struct EnvironmentsSettingsView: View {

    @Environment(AppState.self) private var appState
    @State private var selectedEnvID: UUID?
    @State private var isAddingEnv = false
    @State private var newEnvName  = ""

    private var selectedEnv: MyEnvironment? {
        appState.environments.first { $0.id == selectedEnvID }
    }

    var body: some View {
        HStack(spacing: 0) {
            // Environments list
            VStack(spacing: 0) {
                List(appState.environments, selection: $selectedEnvID) { env in
                    Text(env.name)
                        .tag(env.id)
                }
                .listStyle(.sidebar)

                Divider()

                HStack {
                    Button {
                        isAddingEnv = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .buttonStyle(.plain)

                    Button {
                        if let id = selectedEnvID {
                            appState.removeEnvironment(id: id)
                            selectedEnvID = nil
                        }
                    } label: {
                        Image(systemName: "minus")
                    }
                    .buttonStyle(.plain)
                    .disabled(selectedEnvID == nil)

                    Spacer()
                }
                .padding(6)
            }
            .frame(width: 160)

            Divider()

            // Variables editor
            if let env = selectedEnv {
                EnvironmentVariablesView(environment: env)
            } else {
                VStack(spacing: 8) {
                    Text("Select an environment")
                        .foregroundStyle(.secondary)
                    Button("+ New Environment") {
                        isAddingEnv = true
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .alert("New Environment", isPresented: $isAddingEnv) {
            TextField("Name", text: $newEnvName)
            Button("Create") {
                let env = MyEnvironment(name: newEnvName)
                appState.addEnvironment(env)
                selectedEnvID  = env.id
                newEnvName     = ""
            }
            .disabled(newEnvName.trimmingCharacters(in: .whitespaces).isEmpty)
            Button("Cancel", role: .cancel) { newEnvName = "" }
        }
    }
}

// MARK: - EnvironmentVariablesView

struct EnvironmentVariablesView: View {

    let environment: MyEnvironment

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(environment.variables) { variable in
                    HStack(spacing: 8) {
                        Toggle("", isOn: .constant(variable.enabled))
                            .labelsHidden()
                            .toggleStyle(.checkbox)
                            .frame(width: 16)

                        Text(variable.key)
                            .font(.system(size: 12, design: .monospaced))
                            .frame(width: 120, alignment: .leading)

                        Text(variable.displayValue)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(variable.isSecret ? .secondary : .primary)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        if variable.isSecret {
                            Image(systemName: "lock.fill")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)

                    Divider()
                }

                if environment.variables.isEmpty {
                    Text("No variables")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding()
                }
            }
        }
    }
}
