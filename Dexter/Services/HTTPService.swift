//
//  HTTPService.swift
//  Dexter
//
//  Created by Felipe Vasconcelos Andres on 05/05/26.
//
import Foundation

// MARK: - HTTPService
//
// "actor" é como uma class, mas thread-safe por design.
// O Swift garante que apenas uma tarefa acessa o actor por vez —
// sem locks manuais, sem race conditions.
//
// Por que isso importa aqui?
// URLSession pode devolver respostas em threads diferentes.
// O actor serializa tudo automaticamente.

actor HTTPService {

    // Singleton: uma instância compartilhada pelo app inteiro.
    static let shared = HTTPService()

    // URLSession configurada sem cookies e com timeouts razoáveis.
    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest  = 30
        config.timeoutIntervalForResource = 60
        config.httpShouldSetCookies       = false
        config.httpCookieAcceptPolicy     = .never
        self.session = URLSession(configuration: config)
    }

    // MARK: - Send
    //
    // Recebe uma Request e um resolver de variáveis (ex: {{base_url}}).
    // Retorna uma Response — nunca lança erro para a UI.
    // Erros de rede viram Response com statusCode == 0.

    func send(
        _ request: Request,
        resolver: (any EnvironmentResolving)? = nil
    ) async -> Response {

        // 1. Resolve a URL (substitui {{variáveis}})
        guard let url = request.resolvedURL(with: resolver) else {
            return invalidURLResponse(for: request)
        }

        // 2. Monta o URLRequest
        var urlRequest       = URLRequest(url: url)
        urlRequest.httpMethod = request.method.rawValue

        // 3. Headers resolvidos
        let headers = request.resolvedHeaders(with: resolver)
        headers.forEach { urlRequest.setValue($1, forHTTPHeaderField: $0) }

        // 4. Body
        if request.method.allowsBody {
            switch request.body.type {
            case .formData:
                // multipart/form-data precisa de boundary gerado na hora
                let (data, boundary) = buildMultipart(
                    fields:   request.body.formFields,
                    resolver: resolver
                )
                urlRequest.httpBody = data
                urlRequest.setValue(
                    "multipart/form-data; boundary=\(boundary)",
                    forHTTPHeaderField: "Content-Type"
                )
            default:
                urlRequest.httpBody = request.resolvedBodyData(with: resolver)
            }
        }

        // 5. Dispara — captura o tempo antes e depois
        let startedAt = Date()

        do {
            let (data, urlResponse) = try await session.data(for: urlRequest)
            let timing = makeTiming(start: startedAt)

            return Response.from(
                requestID:   request.id,
                urlResponse: urlResponse,
                data:        data,
                timing:      timing,
                finalURL:    urlResponse.url
            )

        } catch {
            let timing = makeTiming(start: startedAt)
            return Response.networkError(
                requestID: request.id,
                error:     error,
                timing:    timing
            )
        }
    }

    // MARK: - Multipart builder
    //
    // Constrói o body de um form-data com boundary único.
    // Retorna o Data pronto e o boundary para o Content-Type header.

    private func buildMultipart(
        fields:   [KeyValuePair],
        resolver: (any EnvironmentResolving)?
    ) -> (Data, String) {

        let boundary = "Dexter-\(UUID().uuidString)"
        var data     = Data()

        for field in fields where field.enabled && !field.key.isEmpty {
            let key   = resolver?.resolve(field.key)   ?? field.key
            let value = resolver?.resolve(field.value) ?? field.value

            // Cada campo é separado pelo boundary
            data.appendString("--\(boundary)\r\n")
            data.appendString("Content-Disposition: form-data; name=\"\(key)\"\r\n\r\n")
            data.appendString("\(value)\r\n")
        }
        data.appendString("--\(boundary)--\r\n")

        return (data, boundary)
    }

    // MARK: - Timing
    //
    // Calcula o tempo total de resposta.
    // Na Etapa 3 isso será substituído por URLSessionTaskMetrics
    // para breakdown real de DNS / TCP / TLS / TTFB / download.

    private func makeTiming(start: Date) -> ResponseTiming {
        let totalMs = Date().timeIntervalSince(start) * 1_000
        return ResponseTiming(
            requestedAt: start,
            dnsMs:       totalMs * 0.05,
            tcpMs:       totalMs * 0.10,
            tlsMs:       totalMs * 0.15,
            ttfbMs:      totalMs * 0.55,
            downloadMs:  totalMs * 0.15
        )
    }

    // MARK: - Helpers

    private func invalidURLResponse(for request: Request) -> Response {
        Response(
            requestID:  request.id,
            statusCode: 0,
            statusText: "URL inválida: \(request.urlString)",
            body:       .text("URL inválida ou vazia."),
            timing:     ResponseTiming(requestedAt: Date())
        )
    }
}

// MARK: - Data + appendString helper

private extension Data {
    mutating func appendString(_ string: String) {
        if let data = string.data(using: .utf8) {
            append(data)
        }
    }
}
