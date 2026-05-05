//
//  CollectionStore.swift
//  Dexter
//
//  Created by Felipe Vasconcelos Andres on 05/05/26.
//

import Foundation

// MARK: - CollectionStore
//
// Responsável por ler e salvar Collections como arquivos .json
// em ~/Documents/Dexter/collections/
//
// Também é um "actor" porque FileManager não é thread-safe —
// duas tarefas não devem ler/escrever o mesmo arquivo ao mesmo tempo.

actor CollectionStore {

    // MARK: - Propriedades

    // URL base onde todas as collections ficam salvas
    let baseURL: URL

    // MARK: - Init

    init() {
        // ~/Documents/Dexter/collections/
        let docs    = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dexterDir = docs.appendingPathComponent("Dexter", isDirectory: true)
        self.baseURL  = dexterDir.appendingPathComponent("collections", isDirectory: true)

        // Cria a pasta se não existir
        try? FileManager.default.createDirectory(
            at: baseURL,
            withIntermediateDirectories: true
        )

        // Cria o .gitignore na pasta raiz do Dexter
        createGitignoreIfNeeded(in: dexterDir)
    }

    // MARK: - Carregar

    // Carrega todas as collections disponíveis no disco.
    // Ignora arquivos corrompidos silenciosamente.
    func loadAll() -> [Collection] {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at:                        baseURL,
            includingPropertiesForKeys: [.contentModificationDateKey]
        ) else { return [] }

        return urls
            .filter { $0.pathExtension == "json" }
            .compactMap { url -> Collection? in
                try? Collection.from(fileURL: url)
            }
            .sorted { $0.updatedAt > $1.updatedAt }  // mais recente primeiro
    }

    // Carrega uma collection específica pelo ID
    func load(id: UUID) -> Collection? {
        loadAll().first { $0.id == id }
    }

    // MARK: - Salvar

    // Salva uma collection em disco como JSON formatado (git-friendly).
    func save(_ collection: Collection) throws {
        let url  = fileURL(for: collection)
        let data = try collection.toJSONData(pretty: true)
        try data.write(to: url, options: .atomic)
        // .atomic = escreve em arquivo temporário e faz rename
        // Evita arquivo corrompido se o app fechar no meio da escrita
    }

    // MARK: - Deletar

    func delete(id: UUID) {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: baseURL,
            includingPropertiesForKeys: nil
        ) else { return }

        for url in urls where url.pathExtension == "json" {
            if let col = try? Collection.from(fileURL: url), col.id == id {
                try? FileManager.default.removeItem(at: url)
                return
            }
        }
    }

    // MARK: - TODO Import Postman

//    func importPostman(fileURL url: URL) throws -> Collection {
//        let collection = try Collection.fromPostman(fileURL: url)
//        try save(collection)
//        return collection
//    }

    // MARK: - Helpers privados

    private func fileURL(for collection: Collection) -> URL {
        baseURL.appendingPathComponent(collection.suggestedFileName)
    }

    // Cria o .gitignore na pasta ~/Documents/Dexter/ se ainda não existir.
    // Garante que production.json e history.db não vão pro git por acidente.
    private func createGitignoreIfNeeded(in dexterDir: URL) {
        let url = dexterDir.appendingPathComponent(".gitignore")
        guard !FileManager.default.fileExists(atPath: url.path) else { return }

        let content = """
        # Gerado automaticamente pelo Dexter
        environments/production.json
        environments/prod.json
        .dexter-cache/
        history.db
        *.keychain
        """
        try? content.write(to: url, atomically: true, encoding: .utf8)
    }
}
