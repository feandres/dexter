//
//  HistoryStore.swift
//  Dexter
//
//  Created by Felipe Vasconcelos Andres on 05/05/26.
//

import Foundation

// HistoryStore sem GRDB — usa UserDefaults para persistência simples.
// Funcional para desenvolvimento. Substitua por GRDB quando quiser
// mais capacidade de busca ou volume maior de histórico.

actor HistoryStore {

    private let key = "dexter.history"
    private let maxEntries = 200

    // MARK: - Salvar

    func save(_ entry: HistoryEntry) {
        var records = loadRecords()

        let record = HistoryEntryRecord(entry: entry)
        records.insert(record, at: 0)

        if records.count > maxEntries {
            records = Array(records.prefix(maxEntries))
        }

        if let data = try? JSONEncoder().encode(records) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    // MARK: - Ler

    func recent(limit: Int = 50) -> [HistoryEntry] {
        Array(loadRecords().prefix(limit)).compactMap { $0.toEntry() }
    }

    func search(query: String, limit: Int = 100) -> [HistoryEntry] {
        guard !query.isEmpty else { return recent(limit: limit) }
        let q = query.lowercased()
        return loadRecords()
            .filter {
                $0.urlString.lowercased().contains(q) ||
                $0.requestName.lowercased().contains(q)
            }
            .prefix(limit)
            .compactMap { $0.toEntry() }
    }

    func clear() {
        UserDefaults.standard.removeObject(forKey: key)
    }

    func count() -> Int {
        loadRecords().count
    }

    // MARK: - Privado

    private func loadRecords() -> [HistoryEntryRecord] {
        guard
            let data    = UserDefaults.standard.data(forKey: key),
            let records = try? JSONDecoder().decode([HistoryEntryRecord].self, from: data)
        else { return [] }
        return records
    }
}

// MARK: - HistoryEntryRecord
// Versão Codable do HistoryEntry para persistência.

private struct HistoryEntryRecord: Codable {
    let id:            String
    let requestJSON:   String
    let statusCode:    Int
    let durationMs:    Double
    let bodyByteCount: Int
    let executedAt:    Date

    var urlString:    String
    var requestName:  String
    var method:       String

    init(entry: HistoryEntry) {
        id            = entry.id.uuidString
        statusCode    = entry.response.statusCode
        durationMs    = entry.response.timing.totalMs
        bodyByteCount = entry.response.bodyByteCount
        executedAt    = entry.executedAt
        urlString     = entry.request.urlString
        requestName   = entry.request.name
        method        = entry.request.method.rawValue

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        requestJSON = (try? enc.encode(entry.request))
            .flatMap { String(data: $0, encoding: .utf8) } ?? ""
    }

    func toEntry() -> HistoryEntry? {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        guard
            let data    = requestJSON.data(using: .utf8),
            let request = try? dec.decode(Request.self, from: data)
        else { return nil }

        let timing   = ResponseTiming(requestedAt: executedAt, downloadMs: durationMs)
        let response = Response(
            requestID:     request.id,
            statusCode:    statusCode,
            statusText:    HTTPURLResponse.localizedString(forStatusCode: statusCode),
            timing:        timing,
            bodyByteCount: bodyByteCount
        )
        return HistoryEntry(request: request, response: response, executedAt: executedAt)
    }
}
