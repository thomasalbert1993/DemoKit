import Foundation

/// What a screenshot run asks of the app at launch: a locale, a typed route to apply, and
/// the settings that keep the capture reproducible.
///
/// The test side encodes it as launch arguments, the app decodes it before building its UI:
///
/// ```swift
/// // UI test bundle
/// app.launchArguments = try DemoLaunch(locale: .frFR, route: .home(cue: "12")).launchArguments()
///
/// // App
/// if let launch = DemoLaunch<ScreenshotRoute>.current() { … }
/// ```
///
/// The route is any `Codable` type the app and its UI test bundle share.
public struct DemoLaunch<Route: Codable & Sendable>: Codable, Sendable {

    /// The locale the app runs in.
    public var locale: DemoLocale

    /// What the app shows once ready.
    public var route: Route

    /// The instant the demo content is dated from, so relative dates read the same on every
    /// run; the system clock when `nil`.
    public var fixedTime: Date?

    /// The interface orientation.
    public var orientation: ShotOrientation

    /// The interface appearance.
    public var appearance: DemoAppearance

    /// The identifier of the `DemoCatalog` to seed (see `DemoCatalog.identifier`), `nil` for
    /// the app's own demo content. The catalog itself lives in the app; only its name
    /// crosses from the test to the app.
    public var catalog: String?

    /// The name of the environment the demo plays in (see `DemoCatalog.makeEnvironment`),
    /// `nil` for the catalog's own. Like the catalog, only the name crosses to the app, which
    /// resolves it.
    public var environment: String?

    /// Creates a launch descriptor.
    ///
    /// - Parameter locale: The locale the app runs in.
    /// - Parameter route: What the app shows once ready.
    /// - Parameter fixedTime: The instant the demo content is dated from, `nil` for the system clock.
    /// - Parameter orientation: The interface orientation.
    /// - Parameter appearance: The interface appearance.
    /// - Parameter catalog: The identifier of the catalog to seed, `nil` for the app's own.
    /// - Parameter environment: The name of the environment to play in, `nil` for the catalog's own.
    public init(locale: DemoLocale, route: Route, fixedTime: Date? = nil, orientation: ShotOrientation = .portrait, appearance: DemoAppearance = .dark, catalog: String? = nil, environment: String? = nil) {
        self.locale = locale
        self.route = route
        self.fixedTime = fixedTime
        self.orientation = orientation
        self.appearance = appearance
        self.catalog = catalog
        self.environment = environment
    }

    /// The clock the demo content is dated with: stopped at `fixedTime`, else the system's.
    public var clock: DemoClock {
        fixedTime.map(DemoClock.fixed) ?? .system
    }

    /// The launch argument carrying the descriptor: `-demo-launch <base64 JSON>`.
    public static var argumentName: String { "-demo-launch" }

    /// The environment variable carrying the descriptor when no argument does.
    public static var environmentName: String { "DEMO_LAUNCH" }

    /// Whether the process was launched with a descriptor. Cheap: nothing is decoded.
    ///
    /// - Parameter processInfo: The process to look at.
    public static func isPresent(in processInfo: ProcessInfo = .processInfo) -> Bool {
        isPresent(arguments: processInfo.arguments, environment: processInfo.environment)
    }

    /// Whether a launch carried a descriptor. Cheap: nothing is decoded.
    ///
    /// - Parameter arguments: The process arguments.
    /// - Parameter environment: The process environment.
    public static func isPresent(arguments: [String], environment: [String: String]) -> Bool {
        arguments.contains(argumentName) || environment[environmentName] != nil
    }

    /// The descriptor the process was launched with, `nil` when there is none or it can't be
    /// read.
    ///
    /// - Parameter processInfo: The process to look at.
    public static func current(from processInfo: ProcessInfo = .processInfo) -> DemoLaunch? {
        current(arguments: processInfo.arguments, environment: processInfo.environment)
    }

    /// The descriptor a launch carried: the argument's value, else the environment's; `nil`
    /// when there is none or it can't be read.
    ///
    /// - Parameter arguments: The process arguments.
    /// - Parameter environment: The process environment.
    public static func current(arguments: [String], environment: [String: String]) -> DemoLaunch? {
        let encoded: String?
        if let index = arguments.firstIndex(of: argumentName), arguments.indices.contains(index + 1) {
            encoded = arguments[index + 1]
        } else {
            encoded = environment[environmentName]
        }
        guard let encoded else { return nil }
        return try? decode(encoded)
    }

    /// The descriptor as a base64 string of its JSON.
    ///
    /// Base64 rather than raw JSON: the value also lands in the user defaults' argument
    /// domain, whose parser reads a leading `(` or `{` as property list syntax.
    public func encoded() throws -> String {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(self).base64EncodedString()
    }

    /// Decodes a descriptor from the string `encoded()` produced.
    ///
    /// - Parameter encoded: The base64 JSON.
    public static func decode(_ encoded: String) throws -> DemoLaunch {
        guard let data = Data(base64Encoded: encoded) else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "The demo launch argument isn't base64"))
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(DemoLaunch.self, from: data)
    }

    /// The launch arguments the test side passes: the descriptor, then the locale's.
    public func launchArguments() throws -> [String] {
        try [Self.argumentName, encoded()] + locale.launchArguments
    }
}
