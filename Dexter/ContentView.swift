//
//  ContentView.swift
//  Dexter
//
//  Created by Felipe Vasconcelos Andres on 05/05/26.
//

import SwiftUI

struct ContentView: View {

    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState

        NavigationSplitView {
            SidebarView()
        } detail: {
            EditorPane()
        }
        .navigationSplitViewStyle(.balanced)
        .sheet(isPresented: $state.isCommandPaletteVisible) {
            CommandPaletteView()
                .environment(appState)
        }
        .onReceive(NotificationCenter.default.publisher(for: .newTab)) { _ in
            appState.newTab()
        }
        .onReceive(NotificationCenter.default.publisher(for: .closeTab)) { _ in
            if let id = appState.selectedTabID { appState.closeTab(id: id) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .openCommandPalette)) { _ in
            appState.isCommandPaletteVisible = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .toggleSidebar)) { _ in
            appState.isSidebarVisible.toggle()
        }
        .onReceive(NotificationCenter.default.publisher(for: .sendRequest)) { _ in
            guard let id = appState.selectedTabID else { return }
            Task { await appState.sendRequest(tabID: id) }
        }
    }
}
