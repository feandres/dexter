//
//  DexterCommands.swift
//  Dexter
//
//  Created by Felipe Vasconcelos Andres on 05/05/26.
//

import SwiftUI

// MARK: - DexterCommands
// Define os menus da barra de menus e atalhos de teclado globais.
// Commands é o equivalente SwiftUI ao NSMenu do AppKit.

struct DexterCommands: Commands {

    var body: some Commands {

        // Menu "Arquivo" — itens adicionados após os padrões do sistema
        CommandGroup(after: .newItem) {
            Button("Nova Requisição") {
                // O NotificationCenter é uma forma simples de comunicar
                // ações de menu para o AppState sem criar dependência direta.
                NotificationCenter.default.post(name: .newTab, object: nil)
            }
            .keyboardShortcut("n", modifiers: .command)

            Button("Nova Aba") {
                NotificationCenter.default.post(name: .newTab, object: nil)
            }
            .keyboardShortcut("t", modifiers: .command)

            Button("Fechar Aba") {
                NotificationCenter.default.post(name: .closeTab, object: nil)
            }
            .keyboardShortcut("w", modifiers: .command)

            Divider()

            Button("Importar Collection (Postman)...") {
                NotificationCenter.default.post(name: .importCollection, object: nil)
            }
        }

        // Menu "Visualizar"
        CommandMenu("Visualizar") {
            Button("Command Palette") {
                NotificationCenter.default.post(name: .openCommandPalette, object: nil)
            }
            .keyboardShortcut("k", modifiers: .command)

            Divider()

            Button("Mostrar/Ocultar Sidebar") {
                NotificationCenter.default.post(name: .toggleSidebar, object: nil)
            }
            .keyboardShortcut("b", modifiers: [.command, .option])
        }

        // Menu "Requisição"
        CommandMenu("Requisição") {
            Button("Enviar") {
                NotificationCenter.default.post(name: .sendRequest, object: nil)
            }
            .keyboardShortcut(.return, modifiers: .command)

            Divider()

            Button("Salvar na Collection") {
                NotificationCenter.default.post(name: .saveToCollection, object: nil)
            }
            .keyboardShortcut("s", modifiers: .command)
        }
    }
}

// MARK: - Notification.Name
// Extensão para declarar os nomes das notificações de forma tipada.
// Em vez de strings soltas como "newTab", usamos .newTab — sem typos.

extension Notification.Name {
    static let newTab             = Notification.Name("dexter.newTab")
    static let closeTab           = Notification.Name("dexter.closeTab")
    static let sendRequest        = Notification.Name("dexter.sendRequest")
    static let openCommandPalette = Notification.Name("dexter.openCommandPalette")
    static let toggleSidebar      = Notification.Name("dexter.toggleSidebar")
    static let importCollection   = Notification.Name("dexter.importCollection")
    static let saveToCollection   = Notification.Name("dexter.saveToCollection")
}
