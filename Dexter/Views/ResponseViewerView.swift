import SwiftUI

// MARK: - ResponseSection
// Declarado fora das structs para ser acessível por ResponseViewerView e ResponseStatusBar.

enum ResponseSection: String, CaseIterable {
    case body    = "Body"
    case headers = "Headers"
    case timing  = "Timing"
}

// MARK: - ResponseViewerView

struct ResponseViewerView: View {

    let tab: RequestTab
    @State private var selectedSection: ResponseSection = .body

    var body: some View {
        VStack(spacing: 0) {
            ResponseStatusBar(
                tab: tab,
                selectedSection: $selectedSection
            )
            Divider()

            Group {
                if tab.isLoading {
                    VStack(spacing: 12) {
                        ProgressView()
                        Text("Sending…")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                } else if let error = tab.errorMessage {
                    NetworkErrorView(message: error)

                } else if let response = tab.response {
                    switch selectedSection {
                    case .body:    ResponseBodyView(responseBody: response.body)
                    case .headers: ResponseHeadersView(headers: response.headers)
                    case .timing:  ResponseTimingView(timing: response.timing)
                    }

                } else {
                    EmptyResponseView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

// MARK: - ResponseStatusBar

struct ResponseStatusBar: View {

    let tab: RequestTab
    @Binding var selectedSection: ResponseSection

    var body: some View {
        HStack(spacing: 0) {
            if let response = tab.response {
                HStack(spacing: 14) {
                    Text(response.statusLabel)
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(statusColor(for: response.statusCategory))

                    HStack(spacing: 4) {
                        Image(systemName: "clock").font(.system(size: 10))
                        Text(response.timing.displayLabel)
                    }
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)

                    HStack(spacing: 4) {
                        Image(systemName: "arrow.down.circle").font(.system(size: 10))
                        Text(response.formattedSize)
                    }
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                }
                .padding(.leading, 12)
            }

            Spacer()

            // Section tabs
            HStack(spacing: 0) {
                ForEach(ResponseSection.allCases, id: \.self) { section in
                    Button {
                        selectedSection = section
                    } label: {
                        Text(section.rawValue)
                            .font(.system(size: 12))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .foregroundStyle(
                                selectedSection == section
                                    ? Color.accentColor
                                    : Color.secondary
                            )
                            .overlay(alignment: .bottom) {
                                if selectedSection == section {
                                    Rectangle()
                                        .fill(Color.accentColor)
                                        .frame(height: 1.5)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }

            // Copy button
            if let response = tab.response, let data = response.body.rawData {
                Button {
                    NSPasteboard.general.clearContents()
                    if let str = String(data: data, encoding: .utf8) {
                        NSPasteboard.general.setString(str, forType: .string)
                    }
                } label: {
                    Image(systemName: "doc.on.doc").font(.system(size: 11))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .padding(.trailing, 12)
                .help("Copy response")
            }
        }
        .frame(height: 36)
        .background(.bar)
    }

    private func statusColor(for category: StatusCategory) -> Color {
        switch category {
        case .success:                   return .green
        case .redirection:               return .orange
        case .clientError, .serverError: return .red
        default:                         return .secondary
        }
    }
}

// MARK: - ResponseBodyView

struct ResponseBodyView: View {

    let responseBody: ResponseBody

    var body: some View {
        ScrollView {
            Text(responseBody.displayText)
                .font(.system(size: 12, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
        }
    }
}

// MARK: - ResponseHeadersView

struct ResponseHeadersView: View {

    let headers: [String: String]

    var sortedHeaders: [(String, String)] {
        headers.sorted { $0.key.lowercased() < $1.key.lowercased() }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(sortedHeaders, id: \.0) { key, value in
                    HStack(alignment: .top, spacing: 8) {
                        Text(key)
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .frame(width: 200, alignment: .leading)
                            .textSelection(.enabled)

                        Text(value)
                            .font(.system(size: 11, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)

                    Divider()
                }
            }
        }
    }
}

// MARK: - ResponseTimingView

struct ResponseTimingView: View {

    let timing: ResponseTiming

    private var bars: [(String, Double, Color)] {
        var result: [(String, Double, Color)] = []
        result.append(("DNS",      timing.dnsMs,      .purple))
        result.append(("TCP",      timing.tcpMs,      .blue))
        if let tls = timing.tlsMs {
            result.append(("TLS",  tls,               .teal))
        }
        result.append(("TTFB",     timing.ttfbMs,     .orange))
        result.append(("Download", timing.downloadMs, .green))
        return result
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                GeometryReader { geo in
                    HStack(spacing: 2) {
                        ForEach(bars, id: \.0) { _, ms, color in
                            let width = timing.totalMs > 0
                                ? CGFloat(ms / timing.totalMs) * geo.size.width
                                : 0
                            RoundedRectangle(cornerRadius: 2)
                                .fill(color)
                                .frame(width: max(width - 2, 2), height: 6)
                        }
                    }
                }
                .frame(height: 6)
                .padding(.horizontal, 12)
                .padding(.top, 16)
                .padding(.bottom, 20)

                ForEach(bars, id: \.0) { name, ms, color in
                    HStack {
                        Circle()
                            .fill(color)
                            .frame(width: 7, height: 7)
                        Text(name)
                            .font(.system(size: 12))
                            .frame(width: 72, alignment: .leading)
                        Spacer()
                        Text(String(format: "%.1f ms", ms))
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)

                    Divider()
                }

                HStack {
                    Text("Total")
                        .font(.system(size: 12, weight: .medium))
                        .frame(width: 79, alignment: .leading)
                    Spacer()
                    Text(timing.displayLabel)
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
        }
    }
}

// MARK: - Empty / Error states

struct EmptyResponseView: View {
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "arrow.up.circle.dotted")
                .font(.system(size: 36))
                .foregroundStyle(.quaternary)
            Text("Send a request to see the response")
                .font(.callout)
                .foregroundStyle(.tertiary)
        }
    }
}

struct NetworkErrorView: View {
    let message: String
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 32))
                .foregroundStyle(.red.opacity(0.7))
            Text(message)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
        }
    }
}
