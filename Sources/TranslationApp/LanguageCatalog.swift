import Foundation

struct LanguageOption: Identifiable, Hashable {
    let code: String
    let name: String

    var id: String { code }
    var displayLabel: String { "\(name) (\(code))" }
}

enum LanguageCatalog {
    static let autoDetectCode = "auto"

    static let options: [LanguageOption] = [
        .init(code: "af", name: "Afrikaans"),
        .init(code: "sq", name: "Albanian"),
        .init(code: "am", name: "Amharic"),
        .init(code: "ar", name: "Arabic"),
        .init(code: "hy", name: "Armenian"),
        .init(code: "as", name: "Assamese"),
        .init(code: "az", name: "Azerbaijani"),
        .init(code: "eu", name: "Basque"),
        .init(code: "be", name: "Belarusian"),
        .init(code: "bn", name: "Bengali"),
        .init(code: "bs", name: "Bosnian"),
        .init(code: "bg", name: "Bulgarian"),
        .init(code: "ca", name: "Catalan"),
        .init(code: "zh", name: "Chinese"),
        .init(code: "zh-CN", name: "Chinese (Simplified)"),
        .init(code: "zh-TW", name: "Chinese (Traditional)"),
        .init(code: "hr", name: "Croatian"),
        .init(code: "cs", name: "Czech"),
        .init(code: "da", name: "Danish"),
        .init(code: "nl", name: "Dutch"),
        .init(code: "en", name: "English"),
        .init(code: "et", name: "Estonian"),
        .init(code: "fi", name: "Finnish"),
        .init(code: "fr", name: "French"),
        .init(code: "gl", name: "Galician"),
        .init(code: "ka", name: "Georgian"),
        .init(code: "de", name: "German"),
        .init(code: "el", name: "Greek"),
        .init(code: "gu", name: "Gujarati"),
        .init(code: "he", name: "Hebrew"),
        .init(code: "hi", name: "Hindi"),
        .init(code: "hu", name: "Hungarian"),
        .init(code: "is", name: "Icelandic"),
        .init(code: "id", name: "Indonesian"),
        .init(code: "ga", name: "Irish"),
        .init(code: "it", name: "Italian"),
        .init(code: "ja", name: "Japanese"),
        .init(code: "kn", name: "Kannada"),
        .init(code: "kk", name: "Kazakh"),
        .init(code: "ko", name: "Korean"),
        .init(code: "lo", name: "Lao"),
        .init(code: "lv", name: "Latvian"),
        .init(code: "lt", name: "Lithuanian"),
        .init(code: "mk", name: "Macedonian"),
        .init(code: "ms", name: "Malay"),
        .init(code: "ml", name: "Malayalam"),
        .init(code: "mt", name: "Maltese"),
        .init(code: "mr", name: "Marathi"),
        .init(code: "mn", name: "Mongolian"),
        .init(code: "my", name: "Myanmar"),
        .init(code: "ne", name: "Nepali"),
        .init(code: "no", name: "Norwegian"),
        .init(code: "or", name: "Odia"),
        .init(code: "fa", name: "Persian"),
        .init(code: "pl", name: "Polish"),
        .init(code: "pt", name: "Portuguese"),
        .init(code: "pt-BR", name: "Portuguese (Brazil)"),
        .init(code: "pt-PT", name: "Portuguese (Portugal)"),
        .init(code: "pa", name: "Punjabi"),
        .init(code: "ro", name: "Romanian"),
        .init(code: "ru", name: "Russian"),
        .init(code: "sr", name: "Serbian"),
        .init(code: "si", name: "Sinhala"),
        .init(code: "sk", name: "Slovak"),
        .init(code: "sl", name: "Slovenian"),
        .init(code: "so", name: "Somali"),
        .init(code: "es", name: "Spanish"),
        .init(code: "sw", name: "Swahili"),
        .init(code: "sv", name: "Swedish"),
        .init(code: "ta", name: "Tamil"),
        .init(code: "te", name: "Telugu"),
        .init(code: "th", name: "Thai"),
        .init(code: "tr", name: "Turkish"),
        .init(code: "uk", name: "Ukrainian"),
        .init(code: "ur", name: "Urdu"),
        .init(code: "uz", name: "Uzbek"),
        .init(code: "vi", name: "Vietnamese"),
        .init(code: "cy", name: "Welsh"),
        .init(code: "xh", name: "Xhosa"),
        .init(code: "yi", name: "Yiddish"),
        .init(code: "yo", name: "Yoruba"),
        .init(code: "zu", name: "Zulu")
    ]

    static func option(for code: String) -> LanguageOption? {
        let normalized = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return nil }

        if let exact = options.first(where: { $0.code.caseInsensitiveCompare(normalized) == .orderedSame }) {
            return exact
        }
        return options.first(where: {
            $0.code.lowercased() == normalized.lowercased().replacingOccurrences(of: "_", with: "-")
        })
    }

    static func displayName(for code: String, allowAuto: Bool) -> String {
        let normalized = code.trimmingCharacters(in: .whitespacesAndNewlines)
        if allowAuto && normalized.caseInsensitiveCompare(autoDetectCode) == .orderedSame {
            return "Auto Detect"
        }
        if let option = option(for: normalized) {
            return option.displayLabel
        }
        if normalized.isEmpty {
            return allowAuto ? "Auto Detect" : "Not Set"
        }
        return "Custom (\(normalized))"
    }
}
