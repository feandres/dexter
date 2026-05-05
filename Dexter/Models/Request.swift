//
//  Request.swift
//  Dexter
//
//  Created by Felipe Vasconcelos Andres on 05/05/26.
//
import Foundation

// MARK: - HTTPMethod

enum HTTPMethod: String, Codable, CaseIterable {
    case GET
    case POST
    case PUT
    case PATCH
    case DELETE
    case HEAD
    case OPTIONS

    var allowsBody: Bool {
        switch self {
        case .POST, .PUT, .PATCH: return true
        default:                  return false
        }
    }
}

// MARK: - BodyType

enum BodyType: String, Codable, CaseIterable {
    case none       = "none"
    case json       = "json"
    case raw        = "raw"
    case formData   = "form-data"
    case urlEncoded = "x-www-form-urlencoded"

    var contentType: String? {
        switch self {
        case .none:       return nil
        case .json:       return "application/json"
        case .raw:        return "text/plain"
        case .formData:   return nil
        case .urlEncoded: return "application/x-www-form-urlencoded"
        }
    }

    var displayName: String {
        switch self {
        case .none:       return "None"
        case .json:       return "JSON"
        case .raw:        return "Raw"
        case .formData:   return "Form Data"
        case .urlEncoded: return "URL Encoded"
        }
    }
}

// MARK: - AuthType

enum AuthType: String, Codable, CaseIterable {
    case none   = "none"
    case bearer = "bearer"
    case basic  = "basic"
    case apiKey = "api-key"

    var displayName: String {
        switch self {
        case .none:   return "No Auth"
        case .bearer: return "Bearer Token"
        case .basic:  return "Basic Auth"
        case .apiKey: return "API Key"
        }
    }
}

// MARK: - KeyValuePair

struct KeyValuePair: Codable, Identifiable, Equatable, Hashable {
    var id: UUID            = UUID()
    var key: String         = ""
    var value: String       = ""
    var enabled: Bool       = true
    var description: String = ""

    var activeEntry: (String, String)? {
        guard enabled, !key.isEmpty else { return nil }
        return (key, value)
    }
}

typealias QueryParam = KeyValuePair

// MARK: - RequestBody

struct RequestBody: Codable, Equatable {
    var type: BodyType             = .none
    var raw: String                = ""
    var formFields: [KeyValuePair] = []

    var isEmpty: Bool {
        switch type {
        case .none:
            return true
        case .json, .raw:
            return raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .formData, .urlEncoded:
            return formFields.filter { $0.enabled && !$0.key.isEmpty }.isEmpty
        }
    }

    var isValidJSON: Bool {
        guard type == .json, let data = raw.data(using: .utf8) else {
            return type != .json
        }
        return (try? JSONSerialization.jsonObject(with: data)) != nil
    }

    var prettyJSON: String {
        guard
            type == .json,
            let data = raw.data(using: .utf8),
            let obj  = try? JSONSerialization.jsonObject(with: data),
            let out  = try? JSONSerialization.data(
                withJSONObject: obj,
                options: [.prettyPrinted, .sortedKeys]
            ),
            let str  = String(data: out, encoding: .utf8)
        else { return raw }
        return str
    }
}

// MARK: - AuthConfig

struct AuthConfig: Codable, Equatable {
    var type: AuthType             = .none
    var keychainRef: String?       = nil
    var metadata: [String: String] = [:]

    static let none = AuthConfig()
}

// MARK: - Request

struct Request: Codable, Identifiable, Equatable {
    var id: UUID                    = UUID()
    var name: String                = "New Request"
    var method: HTTPMethod          = .GET
    var urlString: String           = ""
    var queryParams: [QueryParam]   = []
    var headers: [KeyValuePair]     = []
    var body: RequestBody           = RequestBody()
    var auth: AuthConfig            = .none
    var preRequestScript: String?   = nil
    var postResponseScript: String? = nil
    var description: String         = ""
    var createdAt: Date             = Date()
    var updatedAt: Date             = Date()
}

// MARK: - Request + Resolução de variáveis

extension Request {

    func resolvedURL(with resolver: (any EnvironmentResolving)?) -> URL? {
        let base = resolver?.resolve(urlString) ?? urlString
        guard var components = URLComponents(string: base) else { return nil }
        let active = queryParams
            .compactMap { $0.activeEntry }
            .map { URLQueryItem(name: $0.0, value: $0.1) }
        if !active.isEmpty {
            components.queryItems = (components.queryItems ?? []) + active
        }
        return components.url
    }

    func resolvedHeaders(with resolver: (any EnvironmentResolving)?) -> [String: String] {
        var result: [String: String] = [:]
        for pair in headers where pair.enabled && !pair.key.isEmpty {
            let key   = resolver?.resolve(pair.key)   ?? pair.key
            let value = resolver?.resolve(pair.value) ?? pair.value
            result[key] = value
        }
        if let ct = body.type.contentType, result["Content-Type"] == nil {
            result["Content-Type"] = ct
        }
        return result
    }

    func resolvedBodyData(with resolver: (any EnvironmentResolving)?) -> Data? {
        switch body.type {
        case .none:
            return nil
        case .json, .raw:
            let resolved = resolver?.resolve(body.raw) ?? body.raw
            return resolved.data(using: .utf8)
        case .urlEncoded:
            var components = URLComponents()
            components.queryItems = body.formFields
                .filter { $0.enabled && !$0.key.isEmpty }
                .map {
                    URLQueryItem(
                        name:  resolver?.resolve($0.key)   ?? $0.key,
                        value: resolver?.resolve($0.value) ?? $0.value
                    )
                }
            return components.percentEncodedQuery?.data(using: .utf8)
        case .formData:
            return nil
        }
    }
}

// MARK: - Request + Utilitários

extension Request {

    var hasValidURL: Bool {
        !urlString.isEmpty &&
        (urlString.hasPrefix("http") || urlString.hasPrefix("{{"))
    }

    var shortTitle: String {
        name.isEmpty ? (urlString.isEmpty ? "Untitled" : urlString) : name
    }

    mutating func touch() {
        updatedAt = Date()
    }
}

// MARK: - Request + Presets

extension Request {
    static var blank: Request { Request() }

    static func get(_ url: String, name: String = "GET Request") -> Request {
        Request(name: name, method: .GET, urlString: url)
    }

    static func post(_ url: String, json: String = "{}", name: String = "POST Request") -> Request {
        Request(
            name: name,
            method: .POST,
            urlString: url,
            body: RequestBody(type: .json, raw: json)
        )
    }
}
