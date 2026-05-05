//
//  Historyentry.swift
//  Dexter
//
//  Created by Felipe Vasconcelos Andres on 05/05/26.
//

import Foundation

// MARK: - HistoryEntry
// Registro imutável de uma requisição executada.
// Não é Codable completo — o HistoryStore salva/carrega via GRDB (SQLite).
// O body da response não é armazenado (pode ser muito grande).

struct HistoryEntry: Identifiable, Equatable {
    let id: UUID          = UUID()
    let request: Request
    let response: Response
    let executedAt: Date

    init(request: Request, response: Response, executedAt: Date = Date()) {
        self.request     = request
        self.response    = response
        self.executedAt  = executedAt
    }
}

// MARK: - HistoryEntry + Computed
// Atalhos para exibição na sidebar sem precisar acessar request/response diretamente.

extension HistoryEntry {
    var statusCode: Int     { response.statusCode }
    var method: HTTPMethod  { request.method }
    var urlString: String   { request.urlString }
    var durationLabel: String { response.timing.displayLabel }
    var isError: Bool       { response.isError }

    // Texto formatado para exibir na linha do histórico: "GET /users/42"
    var shortLabel: String  { "\(method.rawValue) \(urlString)" }
}
