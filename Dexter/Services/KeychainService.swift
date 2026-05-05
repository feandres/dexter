//
//  KeychainService.swift
//  Dexter
//
//  Created by Felipe Vasconcelos Andres on 05/05/26.
//

import Foundation
import Security

// MARK: - KeychainService
//
// Armazena e recupera valores sensíveis (tokens, senhas, API keys)
// no Keychain do macOS — que é criptografado pelo sistema operacional.
//
// Por que não é um "actor"?
// Security.framework (Keychain) é thread-safe internamente.
// A classe pode ser usada de qualquer thread sem risco.
//
// Por que "final"?
// Impede herança desnecessária — este é um serviço utilitário, não uma base class.

final class KeychainService {

    // Singleton
    static let shared = KeychainService()

    // Identifica os itens do Dexter no Keychain
    // (evita conflito com outros apps que usem a mesma conta)
    private let service = "com.dexter.app"

    private init() {}

    // MARK: - CRUD básico

    // Salva um valor no Keychain.
    // Se já existe uma entrada com essa chave, substitui.
    @discardableResult
    func save(_ value: String, for key: String) -> Bool {
        guard let data = value.data(using: .utf8) else { return false }

        // Remove o existente antes para evitar errSecDuplicateItem
        delete(key: key)

        let query: [CFString: Any] = [
            kSecClass:          kSecClassGenericPassword,
            kSecAttrService:    service,
            kSecAttrAccount:    key,
            kSecValueData:      data,
            // Acessível quando o dispositivo está desbloqueado
            // e não migra para outros dispositivos via backup
            kSecAttrAccessible: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]

        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    // Lê um valor do Keychain pelo nome da chave.
    // Retorna nil se não existir.
    func load(key: String) -> String? {
        let query: [CFString: Any] = [
            kSecClass:       kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: key,
            kSecReturnData:  true,
            kSecMatchLimit:  kSecMatchLimitOne,
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        guard
            status == errSecSuccess,
            let data = result as? Data,
            let value = String(data: data, encoding: .utf8)
        else { return nil }

        return value
    }

    // Remove um valor do Keychain.
    @discardableResult
    func delete(key: String) -> Bool {
        let query: [CFString: Any] = [
            kSecClass:       kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: key,
        ]
        let status = SecItemDelete(query as CFDictionary)
        // errSecItemNotFound também é OK — já não existe, objetivo atingido
        return status == errSecSuccess || status == errSecItemNotFound
    }

    // MARK: - Helpers de autenticação
    //
    // Estes métodos convenientes são chamados pelo HTTPService
    // para resolver o token de uma Request antes de enviá-la.

    // Gera a chave de referência para um token
    // Exemplo: "dexter.bearer.3F2A1B-..."
    func keychainRef(for requestID: UUID, authType: AuthType) -> String {
        "dexter.\(authType.rawValue).\(requestID.uuidString)"
    }

    // Salva o token de autenticação de uma Request no Keychain
    func saveToken(_ token: String, for requestID: UUID, authType: AuthType) {
        let ref = keychainRef(for: requestID, authType: authType)
        save(token, for: ref)
    }

    // Carrega o token de autenticação de uma Request
    func loadToken(for requestID: UUID, authType: AuthType) -> String? {
        let ref = keychainRef(for: requestID, authType: authType)
        return load(key: ref)
    }

    // Remove o token de autenticação de uma Request
    func deleteToken(for requestID: UUID, authType: AuthType) {
        let ref = keychainRef(for: requestID, authType: authType)
        delete(key: ref)
    }

    // Resolve o header de Authorization completo para uma Request.
    // Chamado pelo HTTPService antes de montar o URLRequest.
    func authorizationHeader(for request: Request) -> (key: String, value: String)? {
        let auth = request.auth

        switch auth.type {
        case .none:
            return nil

        case .bearer:
            guard
                let ref   = auth.keychainRef,
                let token = load(key: ref)
            else { return nil }
            return ("Authorization", "Bearer \(token)")

        case .basic:
            let username = auth.metadata["username"] ?? ""
            guard
                let ref      = auth.keychainRef,
                let password = load(key: ref)
            else { return nil }
            let credentials = "\(username):\(password)"
            guard let data  = credentials.data(using: .utf8) else { return nil }
            return ("Authorization", "Basic \(data.base64EncodedString())")

        case .apiKey:
            let headerName = auth.metadata["headerName"] ?? "X-API-Key"
            guard
                let ref = auth.keychainRef,
                let key = load(key: ref)
            else { return nil }
            return (headerName, key)
        }
    }
}
