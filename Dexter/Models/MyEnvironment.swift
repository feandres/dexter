//
//  Environment.swift
//  Dexter
//
//  Created by Felipe Vasconcelos Andres on 05/05/26.
//

import Foundation

// MARK: - EnvironmentResolving

 protocol EnvironmentResolving {
     func resolve(_ string: String) -> String
 }

// MARK: - EnvironmentVariable

struct MyEnvironmentVariable: Codable, Identifiable, Equatable, Hashable {
    var id: UUID            = UUID()
    var key: String         = ""
    var value: String       = ""
    var enabled: Bool       = true
    var isSecret: Bool      = false   // valor exibido como •••• na UI
    var description: String = ""

    // Exibe o valor mascarado se for secret
    var displayValue: String {
        isSecret ? String(repeating: "•", count: min(value.count, 20)) : value
    }
}

// MARK: - Environment

struct MyEnvironment: Codable, Identifiable, Equatable {
    var id: UUID                            = UUID()
    var name: String                        = "New Environment"
    var variables: [MyEnvironmentVariable]    = []
    var createdAt: Date                     = Date()
    var updatedAt: Date                     = Date()

    // Retorna o valor de uma variável pelo nome, ou nil se não existir / desabilitada
    func value(for key: String) -> String? {
        variables.first { $0.key == key && $0.enabled }?.value
    }
}

// MARK: - Environment + EnvironmentResolving

extension MyEnvironment: EnvironmentResolving {

    // Substitui todas as ocorrências de {{chave}} pelo valor correspondente.
    // Faz até 5 passes para suportar variáveis aninhadas: {{base_url}} onde
    // base_url = "https://{{host}}" e host = "api.example.com"
    func resolve(_ string: String) -> String {
        var result = string
        var pass   = 0
        let pattern = #"\{\{([^{}]+)\}\}"#

        while result.contains("{{"), pass < 5 {
            let before = result

            if let regex = try? NSRegularExpression(pattern: pattern) {
                let range   = NSRange(result.startIndex..., in: result)
                let matches = regex.matches(in: result, range: range).reversed()

                for match in matches {
                    guard
                        let fullRange = Range(match.range,    in: result),
                        let keyRange  = Range(match.range(at: 1), in: result)
                    else { continue }

                    let key = String(result[keyRange])
                    if let resolved = value(for: key) {
                        result.replaceSubrange(fullRange, with: resolved)
                    }
                }
            }

            if result == before { break }  // nenhuma substituição feita, para
            pass += 1
        }

        return result
    }
}

// MARK: - Environment + Presets

extension MyEnvironment {

    static func dev(baseURL: String = "http://localhost:3000") -> MyEnvironment {
        MyEnvironment(
            name: "Development",
            variables: [
                MyEnvironmentVariable(key: "base_url", value: baseURL),
                MyEnvironmentVariable(key: "token",    value: "", isSecret: true),
            ]
        )
    }

    static func staging(baseURL: String = "https://staging.example.com") -> MyEnvironment {
        MyEnvironment(
            name: "Staging",
            variables: [
                MyEnvironmentVariable(key: "base_url", value: baseURL),
                MyEnvironmentVariable(key: "token",    value: "", isSecret: true),
            ]
        )
    }

    static func production(baseURL: String = "https://api.example.com") -> MyEnvironment {
        MyEnvironment(
            name: "Production",
            variables: [
                MyEnvironmentVariable(key: "base_url", value: baseURL),
                MyEnvironmentVariable(key: "token",    value: "", isSecret: true),
            ]
        )
    }
}

// MARK: - DynamicVariable
// Variáveis geradas automaticamente em tempo de execução.
// Uso: {{timestamp}}, {{uuid}}, {{randomInt}} nas requests.

enum DynamicVariable: String, CaseIterable {
    case timestamp   = "timestamp"
    case isoDate     = "isoDate"
    case uuid        = "uuid"
    case randomInt   = "randomInt"
    case randomFloat = "randomFloat"

    var currentValue: String {
        switch self {
        case .timestamp:   return String(Int(Date().timeIntervalSince1970))
        case .isoDate:     return ISO8601DateFormatter().string(from: Date())
        case .uuid:        return UUID().uuidString
        case .randomInt:   return String(Int.random(in: 0...1_000_000))
        case .randomFloat: return String(format: "%.6f", Double.random(in: 0...1))
        }
    }
}

// MARK: - CompositeResolver
// Encadeia múltiplas fontes: dinâmicas → globais → environment ativo.
// É este resolver que o HTTPService recebe, não o Environment diretamente.

struct CompositeResolver: EnvironmentResolving {
    let environment: MyEnvironment?
    let globals: [String: String]

    init(environment: MyEnvironment? = nil, globals: [String: String] = [:]) {
        self.environment = environment
        self.globals     = globals
    }

    func resolve(_ string: String) -> String {
        var result = string

        // 1. Variáveis dinâmicas ({{timestamp}}, {{uuid}}, etc.)
        for variable in DynamicVariable.allCases {
            result = result.replacingOccurrences(
                of:   "{{\(variable.rawValue)}}",
                with: variable.currentValue
            )
        }

        // 2. Variáveis globais
        for (key, value) in globals {
            result = result.replacingOccurrences(of: "{{\(key)}}", with: value)
        }

        // 3. Environment ativo
        return environment?.resolve(result) ?? result
    }
}
