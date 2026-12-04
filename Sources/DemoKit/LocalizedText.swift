import Foundation

/// A piece of demo copy in several languages, resolved against a locale when the content is
/// built.
///
/// The texts are keyed by language code, so a catalog is authored in Swift and stays
/// `Codable`:
///
/// ```swift
/// let name: LocalizedText = .en("Opening", fr: "Ouverture")
/// let artist: LocalizedText = "Northern Lights"      // the same in every language
/// name.resolved(for: Locale(identifier: "fr_FR"))     // "Ouverture"
/// ```
public struct LocalizedText: Hashable, Codable, Sendable {

    /// The texts by language tag: a bare language ("en", "fr") or a language and a region
    /// ("fr-CA"), the latter winning over the former for a matching locale.
    public var values: [String: String]

    /// The text used when the locale's language has none.
    public var fallback: String

    /// Creates a text from its fallback and its translations.
    ///
    /// - Parameter fallback: The text used when the locale's language has none.
    /// - Parameter values: The texts by language tag.
    public init(_ fallback: String, _ values: [String: String] = [:]) {
        self.fallback = fallback
        self.values = values
    }

    /// A text authored in English and French, the English being the fallback.
    ///
    /// - Parameter english: The English text.
    /// - Parameter french: The French text.
    public static func en(_ english: String, fr french: String) -> LocalizedText {
        LocalizedText(english, ["en": english, "fr": french])
    }

    /// The text for a locale: its language and region ("fr-CA") when authored, else its
    /// language ("fr"), else `fallback`.
    ///
    /// - Parameter locale: The locale to resolve for, the current one by default.
    public func resolved(for locale: Locale = .current) -> String {
        guard let language = locale.language.languageCode?.identifier else {
            return fallback
        }
        if let region = locale.language.region?.identifier, let text = values["\(language)-\(region)"] {
            return text
        }
        return values[language] ?? fallback
    }

    /// Every language tag that has a text.
    public var languages: Set<String> {
        Set(values.keys)
    }
}

extension LocalizedText: ExpressibleByStringLiteral {

    /// A text that reads the same in every language: a proper noun, a number.
    public init(stringLiteral value: String) {
        self.init(value)
    }
}
