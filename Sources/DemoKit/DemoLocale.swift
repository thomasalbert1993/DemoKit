import Foundation

/// A language and a region a screenshot run targets: "fr-FR", the identifier App Store
/// Connect uses for its locales, and the launch arguments that switch a process to it.
public struct DemoLocale: Hashable, Codable, Sendable {

    /// The language code ("fr").
    public var language: String

    /// The region code ("FR").
    public var region: String

    /// Creates a locale from its language and its region.
    ///
    /// - Parameter language: The language code ("fr").
    /// - Parameter region: The region code ("FR").
    public init(language: String, region: String) {
        self.language = language
        self.region = region
    }

    /// Parses "fr-FR" or "fr_FR"; `nil` when the identifier has no region.
    ///
    /// - Parameter identifier: The locale identifier.
    public init?(identifier: String) {
        let parts = identifier.split(whereSeparator: { $0 == "-" || $0 == "_" })
        guard parts.count == 2 else { return nil }
        self.init(language: String(parts[0]), region: String(parts[1]))
    }

    /// American English.
    public static let enUS = DemoLocale(language: "en", region: "US")

    /// French (France).
    public static let frFR = DemoLocale(language: "fr", region: "FR")

    /// The App Store Connect identifier ("fr-FR"), also the name of a screenshots folder.
    public var identifier: String {
        "\(language)-\(region)"
    }

    /// The Foundation locale.
    public var locale: Locale {
        Locale(identifier: "\(language)_\(region)")
    }

    /// The launch arguments that switch a process to this locale through the user defaults'
    /// argument domain: `-AppleLanguages (fr) -AppleLocale fr_FR`.
    public var launchArguments: [String] {
        ["-AppleLanguages", "(\(language))", "-AppleLocale", "\(language)_\(region)"]
    }
}
