//
//  Response.swift
//  Dexter
//
//  Created by Felipe Vasconcelos Andres on 05/05/26.
//

import Foundation

// MARK: - StatusCategory

enum StatusCategory: Equatable {
    case informational  // 1xx
    case success        // 2xx
    case redirection    // 3xx
    case clientError    // 4xx
    case serverError    // 5xx
    case unknown

    init(code: Int) {
        switch code {
        case 100..<200: self = .informational
        case 200..<300: self = .success
        case 300..<400: self = .redirection
        case 400..<500: self = .clientError
        case 500..<600: self = .serverError
        default:        self = .unknown
        }
    }

    var isError: Bool   { self == .clientError || self == .serverError }
    var isSuccess: Bool { self == .success }
}

// MARK: - ResponseBody

enum ResponseBody {
    case json(Any)
    case text(String)
    case binary(Data)
    case empty

    // Texto formatado para exibir no ResponseViewer
    var displayText: String {
        switch self {
        case .json(let obj):
            guard
                let data = try? JSONSerialization.data(
                    withJSONObject: obj,
                    options: [.prettyPrinted, .sortedKeys]
                ),
                let str = String(data: data, encoding: .utf8)
            else { return "<json decode error>" }
            return str
        case .text(let str):
            return str
        case .binary(let data):
            return "<binary — \(data.formattedSize)>"
        case .empty:
            return ""
        }
    }

    // Dados brutos para copiar ou salvar em arquivo
    var rawData: Data? {
        switch self {
        case .json(let obj):
            return try? JSONSerialization.data(withJSONObject: obj, options: .prettyPrinted)
        case .text(let str):
            return str.data(using: .utf8)
        case .binary(let data):
            return data
        case .empty:
            return nil
        }
    }

    var isEmpty: Bool {
        if case .empty = self { return true }
        return false
    }

    // Extrai um valor pelo caminho de chaves
    // Exemplo: value(at: ["user", "name"]) em {"user": {"name": "Alice"}} retorna "Alice"
    // Exemplo: value(at: ["items", "0"]) em {"items": ["a", "b"]} retorna "a"
    func value(at keyPath: [String]) -> Any? {
        guard case .json(let root) = self else { return nil }
        var current: Any = root
        for segment in keyPath {
            if let dict = current as? [String: Any], let next = dict[segment] {
                current = next
            } else if let index = Int(segment),
                      let array = current as? [Any],
                      array.indices.contains(index) {
                current = array[index]
            } else {
                return nil
            }
        }
        return current
    }
}

// Equatable manual — Any não é Equatable
extension ResponseBody: Equatable {
    static func == (lhs: ResponseBody, rhs: ResponseBody) -> Bool {
        switch (lhs, rhs) {
        case (.empty, .empty):
            return true
        case (.text(let a), .text(let b)):
            return a == b
        case (.binary(let a), .binary(let b)):
            return a == b
        default:
            return false
        }
    }
}

// MARK: - ResponseTiming

struct ResponseTiming: Equatable {
    let requestedAt: Date
    var dnsMs: Double      = 0
    var tcpMs: Double      = 0
    var tlsMs: Double?     = nil   // nil para HTTP puro (sem TLS)
    var ttfbMs: Double     = 0
    var downloadMs: Double = 0

    var totalMs: Double {
        dnsMs + tcpMs + (tlsMs ?? 0) + ttfbMs + downloadMs
    }

    var displayLabel: String {
        totalMs < 1_000
            ? String(format: "%.0f ms", totalMs)
            : String(format: "%.2f s",  totalMs / 1_000)
    }

    static let zero = ResponseTiming(requestedAt: Date())
}

// MARK: - AssertionResult

struct AssertionResult: Identifiable, Equatable {
    let id: UUID           = UUID()
    let description: String
    let passed: Bool
    let actualValue: String?
    let expectedValue: String?

    var summaryLabel: String {
        guard !passed else { return "✓ \(description)" }
        let got      = actualValue   ?? "?"
        let expected = expectedValue ?? "?"
        return "✗ \(description) — expected \(expected), got \(got)"
    }
}

// MARK: - Response

struct Response: Identifiable, Equatable {
    let id: UUID = UUID()
    let requestID: UUID
    let statusCode: Int
    let statusText: String
    let headers: [String: String]
    let body: ResponseBody
    let timing: ResponseTiming
    let bodyByteCount: Int
    let finalURL: URL?
    let assertionResults: [AssertionResult]

    init(
        requestID: UUID,
        statusCode: Int,
        statusText: String,
        headers: [String: String]           = [:],
        body: ResponseBody                  = .empty,
        timing: ResponseTiming,
        bodyByteCount: Int                  = 0,
        finalURL: URL?                      = nil,
        assertionResults: [AssertionResult] = []
    ) {
        self.requestID        = requestID
        self.statusCode       = statusCode
        self.statusText       = statusText
        self.headers          = headers
        self.body             = body
        self.timing           = timing
        self.bodyByteCount    = bodyByteCount
        self.finalURL         = finalURL
        self.assertionResults = assertionResults
    }
}

// MARK: - Response + Computed

extension Response {

    var statusCategory: StatusCategory { StatusCategory(code: statusCode) }
    var isSuccess: Bool { statusCategory.isSuccess }
    var isError:   Bool { statusCategory.isError }

    var statusLabel: String {
        statusCode == 0 ? "Network Error" : "\(statusCode) \(statusText)"
    }

    var formattedSize: String {
        Data(count: bodyByteCount).formattedSize
    }

    var contentType: String? {
        (headers["Content-Type"] ?? headers["content-type"])?
            .split(separator: ";")
            .first
            .map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
    }

    var isJSON:   Bool { contentType?.contains("json") == true }
    var isHTML:   Bool { contentType?.contains("html") == true }
    var isBinary: Bool {
        guard let ct = contentType else { return false }
        return ct.hasPrefix("image/") ||
               ct.hasPrefix("audio/") ||
               ct.hasPrefix("video/") ||
               ct == "application/octet-stream"
    }

    var allAssertionsPassed: Bool {
        assertionResults.isEmpty || assertionResults.allSatisfy(\.passed)
    }
}

// MARK: - Response + Factory

extension Response {

    // Chamado pelo HTTPService após receber dados do URLSession
    static func from(
        requestID: UUID,
        urlResponse: URLResponse,
        data: Data,
        timing: ResponseTiming,
        finalURL: URL? = nil
    ) -> Response {
        let http = urlResponse as? HTTPURLResponse
        let code = http?.statusCode ?? 0
        let text = HTTPURLResponse.localizedString(forStatusCode: code)

        var headers: [String: String] = [:]
        (http?.allHeaderFields ?? [:]).forEach { key, value in
            headers["\(key)"] = "\(value)"
        }

        let ct = (headers["Content-Type"] ?? headers["content-type"] ?? "").lowercased()
        let body: ResponseBody

        if data.isEmpty {
            body = .empty
        } else if ct.contains("json"),
                  let obj = try? JSONSerialization.jsonObject(with: data) {
            body = .json(obj)
        } else if !ct.hasPrefix("image/"),
                  !ct.hasPrefix("audio/"),
                  !ct.hasPrefix("video/"),
                  let str = String(data: data, encoding: .utf8) {
            body = .text(str)
        } else {
            body = .binary(data)
        }

        return Response(
            requestID:     requestID,
            statusCode:    code,
            statusText:    text,
            headers:       headers,
            body:          body,
            timing:        timing,
            bodyByteCount: data.count,
            finalURL:      finalURL
        )
    }

    // Chamado quando o URLSession lança um erro (timeout, sem conexão, etc.)
    static func networkError(
        requestID: UUID,
        error: Error,
        timing: ResponseTiming
    ) -> Response {
        Response(
            requestID:  requestID,
            statusCode: 0,
            statusText: (error as NSError).localizedDescription,
            body:       .text(error.localizedDescription),
            timing:     timing
        )
    }
}

// MARK: - Data + formatação de tamanho

extension Data {
    var formattedSize: String {
        let bytes = Double(count)
        switch bytes {
        case 0:            return "0 B"
        case ..<1_024:     return String(format: "%.0f B",  bytes)
        case ..<1_048_576: return String(format: "%.1f KB", bytes / 1_024)
        default:           return String(format: "%.1f MB", bytes / 1_048_576)
        }
    }
}
