//
//  AppState.swift
//  Dexter
//
//  Created by Felipe Vasconcelos Andres on 05/05/26.
//

import SwiftUI

// MARK: - RequestTab

struct RequestTab: Identifiable, Equatable {
    let id: UUID              = UUID()
    var request: Request      = Request()
    var response: Response?   = nil
    var isLoading: Bool       = false
    var errorMessage: String? = nil
    var isDirty: Bool         = false

    var title: String { request.shortTitle }

    init(request: Request = Request()) {
        self.request = request
    }
}

// MARK: - AppState

@Observable
final class AppState {

    // MARK: Abas
    var tabs: [RequestTab]   = [RequestTab()]
    var selectedTabID: UUID? = nil

    var selectedTab: RequestTab? {
        tabs.first { $0.id == selectedTabID }
    }

    // MARK: Collections
    var collections: [Collection] = []

    // MARK: Environments
    var environments: [MyEnvironment] = []
    var activeEnvironmentID: UUID?    = nil

    var activeEnvironment: MyEnvironment? {
        environments.first { $0.id == activeEnvironmentID }
    }

    var resolver: CompositeResolver {
        CompositeResolver(environment: activeEnvironment)
    }

    // MARK: Histórico
    var recentHistory: [HistoryEntry] = []

    // MARK: UI
    var isCommandPaletteVisible = false
    var isSidebarVisible        = true

    // MARK: Services
    // Instâncias únicas — criadas uma vez e reutilizadas
    private let collectionStore = CollectionStore()
    private let historyStore    = HistoryStore()

    // MARK: Init
    init() {
        selectedTabID = tabs.first?.id
        Task { await loadInitialData() }
    }

    // Carrega collections e histórico do disco ao iniciar
    @MainActor
    private func loadInitialData() async {
        // Collections do disco — CollectionStore também é actor
        let loaded = await collectionStore.loadAll()
        collections = loaded

        // Histórico — HistoryStore é actor, precisa de await
        let history = await historyStore.recent(limit: 50)
        recentHistory = history
    }
}

// MARK: - Ações de Abas

extension AppState {

    func newTab(with request: Request? = nil) {
        let tab = RequestTab(request: request ?? Request())
        tabs.append(tab)
        selectedTabID = tab.id
    }

    func closeTab(id: UUID) {
        guard tabs.count > 1 else { return }
        let index = tabs.firstIndex { $0.id == id }
        tabs.removeAll { $0.id == id }
        if selectedTabID == id {
            let newIndex  = max(0, (index ?? 1) - 1)
            selectedTabID = tabs[safe: newIndex]?.id ?? tabs.first?.id
        }
    }

    func updateTab(_ tab: RequestTab) {
        guard let i = tabs.firstIndex(where: { $0.id == tab.id }) else { return }
        tabs[i] = tab
    }

    func openRequest(_ request: Request) {
        if let existing = tabs.first(where: { $0.request.id == request.id }) {
            selectedTabID = existing.id
        } else {
            newTab(with: request)
        }
    }
}

// MARK: - Ações de Requisição

extension AppState {

    @MainActor
    func sendRequest(tabID: UUID) async {
        guard let index = tabs.firstIndex(where: { $0.id == tabID }) else { return }

        tabs[index].isLoading    = true
        tabs[index].response     = nil
        tabs[index].errorMessage = nil

        let request = tabs[index].request

        // Injeta o header de autenticação do Keychain, se configurado
        var enrichedRequest = request
        if let authHeader = KeychainService.shared.authorizationHeader(for: request) {
            var headers = enrichedRequest.headers
            // Só injeta se o header não foi definido manualmente
            if !headers.contains(where: { $0.key.lowercased() == authHeader.key.lowercased() }) {
                headers.append(KeyValuePair(key: authHeader.key, value: authHeader.value))
                enrichedRequest.headers = headers
            }
        }

        let response = await HTTPService.shared.send(enrichedRequest, resolver: resolver)

        tabs[index].response  = response
        tabs[index].isLoading = false

        await saveToHistory(request: request, response: response)
    }

    private func saveToHistory(request: Request, response: Response) async {
        let entry = HistoryEntry(request: request, response: response)

        recentHistory.insert(entry, at: 0)
        if recentHistory.count > 200 {
            recentHistory = Array(recentHistory.prefix(200))
        }

        await historyStore.save(entry)
    }
}

// MARK: - Ações de Collections

extension AppState {

    func addCollection(named name: String) {
        let col = Collection(name: name)
        collections.append(col)
        Task { try? await collectionStore.save(col) }
    }

    func deleteCollection(id: UUID) {
        collections.removeAll { $0.id == id }
        Task { await collectionStore.delete(id: id) }
    }

    func addRequest(_ request: Request, toCollection collectionID: UUID) {
        guard let i = collections.firstIndex(where: { $0.id == collectionID }) else { return }
        collections[i].add(request)
        let col = collections[i]
        Task { try? await collectionStore.save(col) }
    }

    func saveCurrentRequestToCollection(collectionID: UUID) {
        guard let request = selectedTab?.request else { return }
        addRequest(request, toCollection: collectionID)
    }
    
    func deleteRequest(_ requestID: UUID, fromCollection collectionID: UUID) {
        guard let i = collections.firstIndex(where: { $0.id == collectionID }) else { return }
        collections[i].remove(id: requestID)
        let col = collections[i]
        Task { try? await collectionStore.save(col) }
    }
}


// MARK: - Ações de Environments

extension AppState {

    func addEnvironment(_ environment: MyEnvironment) {
        environments.append(environment)
    }

    func removeEnvironment(id: UUID) {
        environments.removeAll { $0.id == id }
        if activeEnvironmentID == id { activeEnvironmentID = nil }
    }

    func setActiveEnvironment(id: UUID?) {
        activeEnvironmentID = id
    }
}

// MARK: - Ações de Histórico

extension AppState {

    func searchHistory(query: String) async -> [HistoryEntry] {
        await historyStore.search(query: query)
    }

    func clearHistory() async {
        await historyStore.clear()
        recentHistory = []
    }
}

// MARK: - Array safe subscript

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
