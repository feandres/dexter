//
//  Collection.swift
//  Dexter
//
//  Created by Felipe Vasconcelos Andres on 05/05/26.
//

import Foundation

// MARK: - CollectionItem
// Um item na árvore pode ser uma request ou uma pasta.
// "indirect" é necessário porque CollectionFolder contém [CollectionItem],
// que pode conter CollectionFolder, criando recursão. Sem indirect o
// compilador não consegue calcular o tamanho do tipo em tempo de compilação.

indirect enum CollectionItem: Codable, Identifiable, Equatable {
    case request(Request)
    case folder(CollectionFolder)

    var id: UUID {
        switch self {
        case .request(let r): return r.id
        case .folder(let f):  return f.id
        }
    }

    var name: String {
        switch self {
        case .request(let r): return r.name
        case .folder(let f):  return f.name
        }
    }

    var isFolder: Bool {
        if case .folder = self { return true }
        return false
    }

    var request: Request? {
        if case .request(let r) = self { return r }
        return nil
    }

    var folder: CollectionFolder? {
        if case .folder(let f) = self { return f }
        return nil
    }

    // MARK: Codable manual
    // Necessário porque enum com associated values não sintetiza Codable automaticamente.

    private enum CodingKeys: String, CodingKey { case type, request, folder }
    private enum ItemType: String, Codable      { case request, folder }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .request(let r):
            try container.encode(ItemType.request, forKey: .type)
            try container.encode(r, forKey: .request)
        case .folder(let f):
            try container.encode(ItemType.folder, forKey: .type)
            try container.encode(f, forKey: .folder)
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(ItemType.self, forKey: .type) {
        case .request:
            self = .request(try container.decode(Request.self,         forKey: .request))
        case .folder:
            self = .folder(try container.decode(CollectionFolder.self, forKey: .folder))
        }
    }
}

// MARK: - CollectionFolder

struct CollectionFolder: Codable, Identifiable, Equatable {
    var id: UUID                    = UUID()
    var name: String                = "New Folder"
    var children: [CollectionItem]  = []
    var description: String         = ""

    // Todas as requests dentro desta pasta, recursivamente
    var allRequests: [Request] {
        children.flatMap { item -> [Request] in
            switch item {
            case .request(let r): return [r]
            case .folder(let f):  return f.allRequests
            }
        }
    }
}

// MARK: - Collection

struct Collection: Codable, Identifiable, Equatable {
    var id: UUID                    = UUID()
    var name: String                = "New Collection"
    var description: String         = ""
    var items: [CollectionItem]     = []
    var baseEnvironmentID: UUID?    = nil
    var createdAt: Date             = Date()
    var updatedAt: Date             = Date()
    var schemaVersion: Int          = 1
}

// MARK: - Collection + Computed

extension Collection {

    // Todas as requests da collection, recursivamente (útil para o CLI runner)
    var allRequests: [Request] {
        items.flatMap { item -> [Request] in
            switch item {
            case .request(let r): return [r]
            case .folder(let f):  return f.allRequests
            }
        }
    }

    var requestCount: Int { allRequests.count }
    var isEmpty: Bool     { items.isEmpty }
}

// MARK: - Collection + Mutações

extension Collection {

    mutating func add(_ request: Request) {
        items.append(.request(request))
        touch()
    }

    mutating func addFolder(named name: String) {
        items.append(.folder(CollectionFolder(name: name)))
        touch()
    }

    @discardableResult
    mutating func remove(id: UUID) -> Bool {
        guard removeIn(&items, id: id) else { return false }
        touch()
        return true
    }

    @discardableResult
    mutating func rename(id: UUID, to newName: String) -> Bool {
        guard renameIn(&items, id: id, name: newName) else { return false }
        touch()
        return true
    }

    private mutating func touch() {
        updatedAt = Date()
    }
}

// MARK: - Collection + Serialização

extension Collection {

    // Gera JSON formatado para salvar em disco (legível e git-friendly)
    func toJSONData(pretty: Bool = true) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting    = pretty ? [.prettyPrinted, .sortedKeys] : []
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self)
    }

    // Carrega uma collection a partir de um arquivo .json no disco
    static func from(fileURL: URL) throws -> Collection {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(Collection.self, from: Data(contentsOf: fileURL))
    }

    // Nome sugerido para o arquivo: "Usuários API" → "usuarios_api.json"
    var suggestedFileName: String {
        let slug = name
            .lowercased()
            .components(separatedBy: .whitespacesAndNewlines)
            .joined(separator: "_")
            .filter { $0.isLetter || $0.isNumber || $0 == "_" }
        return "\(slug).json"
    }
}



// MARK: - Helpers recursivos (funções livres, fora das extensões)

private func removeIn(_ items: inout [CollectionItem], id: UUID) -> Bool {
    if let index = items.firstIndex(where: { $0.id == id }) {
        items.remove(at: index)
        return true
    }
    for index in items.indices {
        if case .folder(var folder) = items[index],
           removeIn(&folder.children, id: id) {
            items[index] = .folder(folder)
            return true
        }
    }
    return false
}

private func renameIn(_ items: inout [CollectionItem], id: UUID, name: String) -> Bool {
    for index in items.indices {
        switch items[index] {
        case .request(var r) where r.id == id:
            r.name = name
            r.updatedAt = Date()
            items[index] = .request(r)
            return true
        case .folder(var f) where f.id == id:
            f.name = name
            items[index] = .folder(f)
            return true
        case .folder(var f):
            if renameIn(&f.children, id: id, name: name) {
                items[index] = .folder(f)
                return true
            }
        default:
            break
        }
    }
    return false
}

// MARK: - Erros

enum CollectionError: LocalizedError {
    case invalidFormat
    case unsupportedSchemaVersion(Int)

    var errorDescription: String? {
        switch self {
        case .invalidFormat:
            return "O arquivo não é uma collection válida."
        case .unsupportedSchemaVersion(let v):
            return "Schema versão \(v) não suportado. Atualize o Dexter."
        }
    }
}
