//
//  DexterApp.swift
//  Dexter
//
//  Created by Felipe Vasconcelos Andres on 05/05/26.
//
import SwiftUI

// MARK: - DexterApp
// Ponto de entrada do app. @main indica ao compilador onde começar.
// Só pode existir um @main em todo o projeto.

@main
struct DexterApp: App {

    // @State aqui cria o AppState e mantém ele vivo enquanto o app existir.
    // Diferente de @StateObject (SwiftUI antigo), @State com @Observable
    // é o padrão recomendado a partir do Swift 5.9 / iOS 17 / macOS 14.
    @State private var appState = AppState()

    var body: some Scene {

        // WindowGroup é a cena principal — cria e gerencia a janela do app.
        WindowGroup {
            ContentView()
                // .environment injeta o AppState em toda a hierarquia de views.
                // Qualquer view filho pode acessar com @Environment(AppState.self).
                .environment(appState)
        }
        // Tamanho padrão da janela ao abrir pela primeira vez
        .defaultSize(width: 1280, height: 800)
        // Estilo da toolbar integrado com o conteúdo (padrão macOS moderno)
        .windowToolbarStyle(.unified(showsTitle: true))
        // Atalhos de teclado e menus customizados
        .commands {
            DexterCommands()
        }

        // Janela de Configurações (⌘,)
        Settings {
            SettingsView()
                .environment(appState)
        }
    }
}

// MARK: - SettingsPlaceholderView
// Placeholder para a tela de configurações.
// Será expandida na Etapa 3 com as configurações reais.

private struct SettingsPlaceholderView: View {
    var body: some View {
        Text("Configurações em breve")
            .foregroundStyle(.secondary)
            .frame(width: 400, height: 200)
    }
}
