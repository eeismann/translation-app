import Foundation

enum TranslationProvider: String, CaseIterable, Identifiable {
    case openAI = "OpenAI"
    case anthropic = "Anthropic"

    var id: String { rawValue }

    var defaultModel: String {
        switch self {
        case .openAI:
            return "gpt-4.1-mini"
        case .anthropic:
            return "claude-3-5-haiku-latest"
        }
    }

    var apiKeyURL: URL? {
        switch self {
        case .openAI:
            return URL(string: "https://platform.openai.com/api-keys")
        case .anthropic:
            return URL(string: "https://console.anthropic.com/settings/keys")
        }
    }
}

struct TranslationConfiguration {
    var provider: TranslationProvider
    var apiKey: String
    var model: String
    var sourceLanguageCode: String
    var targetLanguageCode: String
}

enum TranslationServiceError: LocalizedError {
    case missingAPIKey
    case invalidResponse
    case invalidProviderOutput
    case apiError(statusCode: Int, message: String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "Enter an API key before translating."
        case .invalidResponse:
            return "The translation provider returned an invalid response."
        case .invalidProviderOutput:
            return "The model response could not be parsed."
        case .apiError(let statusCode, let message):
            return "Provider error (\(statusCode)): \(message)"
        }
    }
}

final class TranslationService {
    private let session: URLSession
    private let decoder = JSONDecoder()
    private var cache: [String: String] = [:]
    private let cacheLock = NSLock()
    var onDiagnosticEvent: ((String) -> Void)?

    init(session: URLSession = .shared) {
        self.session = session
    }

    func translateBatch(
        texts: [String],
        configuration: TranslationConfiguration
    ) async throws -> [String: String] {
        let apiKey = configuration.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !apiKey.isEmpty else {
            throw TranslationServiceError.missingAPIKey
        }
        emit("translateBatch provider=\(configuration.provider.rawValue) model=\(configuration.model) source=\(configuration.sourceLanguageCode) target=\(configuration.targetLanguageCode) inputCount=\(texts.count)")

        var uniqueTexts: [String] = []
        var seen: Set<String> = []
        for text in texts {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if seen.insert(trimmed).inserted {
                uniqueTexts.append(trimmed)
            }
        }

        guard !uniqueTexts.isEmpty else { return [:] }

        var translated: [String: String] = [:]
        var uncached: [String] = []
        for text in uniqueTexts {
            if let cachedValue = cachedTranslation(for: text, configuration: configuration) {
                translated[text] = cachedValue
            } else {
                uncached.append(text)
            }
        }

        if !uncached.isEmpty {
            emit("cache miss count=\(uncached.count) cache hit count=\(translated.count)")
            let translatedByIndex = try await requestTranslations(
                texts: uncached,
                configuration: configuration
            )

            for (index, originalText) in uncached.enumerated() {
                let value = translatedByIndex[index] ?? originalText
                translated[originalText] = value
                setCachedTranslation(value, for: originalText, configuration: configuration)
            }
        }

        return translated
    }

    private func requestTranslations(
        texts: [String],
        configuration: TranslationConfiguration
    ) async throws -> [Int: String] {
        switch configuration.provider {
        case .openAI:
            return try await requestOpenAITranslations(texts: texts, configuration: configuration)
        case .anthropic:
            return try await requestAnthropicTranslations(texts: texts, configuration: configuration)
        }
    }

    private func requestOpenAITranslations(
        texts: [String],
        configuration: TranslationConfiguration
    ) async throws -> [Int: String] {
        guard let url = URL(string: "https://api.openai.com/v1/chat/completions") else {
            throw TranslationServiceError.invalidResponse
        }
        emit("request OpenAI endpoint=/v1/chat/completions model=\(configuration.model)")

        let payload: [String: Any] = [
            "model": configuration.model,
            "temperature": 0,
            "messages": [
                [
                    "role": "system",
                    "content": systemPrompt(
                        sourceLanguageCode: configuration.sourceLanguageCode,
                        targetLanguageCode: configuration.targetLanguageCode
                    )
                ],
                [
                    "role": "user",
                    "content": userPrompt(texts: texts)
                ]
            ]
        ]

        let data = try await performRequest(
            url: url,
            provider: .openAI,
            headers: [
                "Authorization": "Bearer \(configuration.apiKey)",
                "Content-Type": "application/json"
            ],
            payload: payload
        )

        let response = try decoder.decode(OpenAIResponse.self, from: data)
        guard let content = response.choices.first?.message.content else {
            throw TranslationServiceError.invalidResponse
        }
        emit("OpenAI response received with \(response.choices.count) choices")

        return try decodeModelPayload(content)
    }

    private func requestAnthropicTranslations(
        texts: [String],
        configuration: TranslationConfiguration
    ) async throws -> [Int: String] {
        guard let url = URL(string: "https://api.anthropic.com/v1/messages") else {
            throw TranslationServiceError.invalidResponse
        }
        emit("request Anthropic endpoint=/v1/messages model=\(configuration.model)")

        let payload: [String: Any] = [
            "model": configuration.model,
            "max_tokens": 2048,
            "temperature": 0,
            "system": systemPrompt(
                sourceLanguageCode: configuration.sourceLanguageCode,
                targetLanguageCode: configuration.targetLanguageCode
            ),
            "messages": [
                [
                    "role": "user",
                    "content": userPrompt(texts: texts)
                ]
            ]
        ]

        let data = try await performRequest(
            url: url,
            provider: .anthropic,
            headers: [
                "x-api-key": configuration.apiKey,
                "anthropic-version": "2023-06-01",
                "content-type": "application/json"
            ],
            payload: payload
        )

        let response = try decoder.decode(AnthropicResponse.self, from: data)
        let text = response.content
            .filter { $0.type == "text" }
            .compactMap { $0.text }
            .joined(separator: "\n")

        guard !text.isEmpty else {
            throw TranslationServiceError.invalidResponse
        }
        emit("Anthropic response content blocks=\(response.content.count)")

        return try decodeModelPayload(text)
    }

    private func performRequest(
        url: URL,
        provider: TranslationProvider,
        headers: [String: String],
        payload: [String: Any]
    ) async throws -> Data {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 45

        for (key, value) in headers {
            request.setValue(value, forHTTPHeaderField: key)
        }

        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw TranslationServiceError.invalidResponse
        }
        emit("HTTP status=\(httpResponse.statusCode) provider=\(provider.rawValue)")

        guard (200...299).contains(httpResponse.statusCode) else {
            let message = Self.providerErrorSummary(
                from: data,
                provider: provider
            ) ?? (String(data: data, encoding: .utf8) ?? "Unknown error")
            emit("provider error status=\(httpResponse.statusCode) details=\(message)")
            throw TranslationServiceError.apiError(statusCode: httpResponse.statusCode, message: message)
        }

        return data
    }

    private func decodeModelPayload(_ content: String) throws -> [Int: String] {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        let candidate = extractJSONObject(from: trimmed) ?? trimmed
        guard let data = candidate.data(using: .utf8) else {
            throw TranslationServiceError.invalidProviderOutput
        }

        let payload = try decoder.decode(ModelTranslationPayload.self, from: data)
        emit("parsed translation payload entries=\(payload.translations.count)")
        var translatedByIndex: [Int: String] = [:]
        for item in payload.translations where item.index >= 0 {
            translatedByIndex[item.index] = item.text
        }
        return translatedByIndex
    }

    private func extractJSONObject(from text: String) -> String? {
        guard let firstBrace = text.firstIndex(of: "{"),
              let lastBrace = text.lastIndex(of: "}")
        else {
            return nil
        }
        return String(text[firstBrace...lastBrace])
    }

    private func systemPrompt(sourceLanguageCode: String, targetLanguageCode: String) -> String {
        let sourceInstruction: String
        if sourceLanguageCode.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(LanguageCatalog.autoDetectCode) == .orderedSame {
            sourceInstruction = "Source language: auto-detect per input."
        } else {
            sourceInstruction = "Source language: \(sourceLanguageCode)"
        }

        return """
        You translate UI text exactly.
        \(sourceInstruction)
        Target language: \(targetLanguageCode)
        Return only valid JSON in this format:
        {"translations":[{"index":0,"text":"translated text"}]}
        Keep one output entry per input index.
        """
    }

    private func userPrompt(texts: [String]) -> String {
        let payload = ["texts": texts]
        let data = (try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted])) ?? Data()
        let json = String(data: data, encoding: .utf8) ?? "{\"texts\":[]}"
        return "Translate each entry in this JSON payload:\n\(json)"
    }

    private func cacheKey(for text: String, configuration: TranslationConfiguration) -> String {
        [
            configuration.provider.rawValue,
            configuration.model,
            configuration.sourceLanguageCode,
            configuration.targetLanguageCode,
            text
        ]
        .joined(separator: "|")
    }

    private func cachedTranslation(
        for text: String,
        configuration: TranslationConfiguration
    ) -> String? {
        cacheLock.lock()
        defer { cacheLock.unlock() }
        return cache[cacheKey(for: text, configuration: configuration)]
    }

    private func setCachedTranslation(
        _ value: String,
        for text: String,
        configuration: TranslationConfiguration
    ) {
        cacheLock.lock()
        defer { cacheLock.unlock() }
        cache[cacheKey(for: text, configuration: configuration)] = value
    }

    private func emit(_ message: String) {
        onDiagnosticEvent?(message)
    }

    static func providerErrorSummary(
        from data: Data,
        provider: TranslationProvider
    ) -> String? {
        switch provider {
        case .openAI:
            if let payload = try? JSONDecoder().decode(OpenAIErrorEnvelope.self, from: data),
               let message = payload.error?.message,
               !message.isEmpty {
                let code = payload.error?.code.map { " code=\($0)" } ?? ""
                let type = payload.error?.type.map { " type=\($0)" } ?? ""
                return "\(message)\(type)\(code)"
            }
        case .anthropic:
            if let payload = try? JSONDecoder().decode(AnthropicErrorEnvelope.self, from: data),
               let message = payload.error?.message,
               !message.isEmpty {
                let type = payload.error?.type.map { " type=\($0)" } ?? ""
                return "\(message)\(type)"
            }
        }

        guard let raw = String(data: data, encoding: .utf8), !raw.isEmpty else {
            return nil
        }
        if raw.count > 1800 {
            return String(raw.prefix(1800)) + "... (truncated)"
        }
        return raw
    }
}

private struct ModelTranslationPayload: Decodable {
    struct Item: Decodable {
        let index: Int
        let text: String
    }

    let translations: [Item]
}

private struct OpenAIResponse: Decodable {
    struct Choice: Decodable {
        struct Message: Decodable {
            let content: String
        }

        let message: Message
    }

    let choices: [Choice]
}

private struct AnthropicResponse: Decodable {
    struct ContentBlock: Decodable {
        let type: String
        let text: String?
    }

    let content: [ContentBlock]
}

private struct OpenAIErrorEnvelope: Decodable {
    struct ErrorPayload: Decodable {
        let message: String?
        let type: String?
        let code: String?
    }

    let error: ErrorPayload?
}

private struct AnthropicErrorEnvelope: Decodable {
    struct ErrorPayload: Decodable {
        let type: String?
        let message: String?
    }

    let error: ErrorPayload?
}
