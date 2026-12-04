import Foundation

/// The interface appearance of a capture.
public enum DemoAppearance: String, Hashable, Codable, Sendable {
    case light
    case dark
}

/// The interface orientation of a capture.
public enum ShotOrientation: String, Hashable, Codable, Sendable {
    case portrait
    case landscape
}

/// The device families a shot is taken on.
public struct DeviceFamilies: OptionSet, Hashable, Codable, Sendable {

    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    /// iPhone and iPod touch.
    public static let phone = DeviceFamilies(rawValue: 1 << 0)

    /// iPad.
    public static let pad = DeviceFamilies(rawValue: 1 << 1)

    /// Mac.
    public static let mac = DeviceFamilies(rawValue: 1 << 2)

    /// Every family.
    public static let all: DeviceFamilies = [.phone, .pad, .mac]
}

/// One capture: a route the app applies, and how the capture is taken.
public struct Shot<Route: Codable & Sendable>: Sendable {

    /// The file name's stem ("home-shots"): lowercase, hyphenated.
    public var name: String

    /// What the app shows.
    public var route: Route

    /// The interface orientation.
    public var orientation: ShotOrientation

    /// The interface appearance.
    public var appearance: DemoAppearance

    /// The device families the shot is taken on.
    public var devices: DeviceFamilies

    /// How long to wait after the app reports ready, for the last layout pass to land.
    public var settleDelay: Duration

    /// How long to wait for the app to report ready before giving up on the shot.
    public var readyTimeout: Duration

    /// The gestures played once the route is on screen, before the capture, in order.
    public var steps: [ScreenshotStep]

    /// How long each step waits for its element before the shot fails.
    public var stepTimeout: Duration

    /// The name of the environment this shot plays in, over the plan's; `nil` for the plan's.
    public var environment: String?

    /// Creates a shot.
    ///
    /// - Parameter name: The file name's stem.
    /// - Parameter route: What the app shows.
    /// - Parameter steps: The gestures played once the route is on screen, before the capture.
    /// - Parameter environment: The name of the environment this shot plays in, `nil` for the plan's.
    /// - Parameter orientation: The interface orientation.
    /// - Parameter appearance: The interface appearance.
    /// - Parameter devices: The device families the shot is taken on.
    /// - Parameter settleDelay: The wait after the app reports ready (and after the last step).
    /// - Parameter readyTimeout: The wait for the app to report ready.
    /// - Parameter stepTimeout: The wait of each step for its element.
    public init(
        _ name: String,
        route: Route,
        steps: [ScreenshotStep] = [],
        environment: String? = nil,
        orientation: ShotOrientation = .portrait,
        appearance: DemoAppearance = .dark,
        devices: DeviceFamilies = .all,
        settleDelay: Duration = .milliseconds(500),
        readyTimeout: Duration = .seconds(60),
        stepTimeout: Duration = .seconds(10)
    ) {
        self.name = name
        self.route = route
        self.steps = steps
        self.environment = environment
        self.orientation = orientation
        self.appearance = appearance
        self.devices = devices
        self.settleDelay = settleDelay
        self.readyTimeout = readyTimeout
        self.stepTimeout = stepTimeout
    }
}

/// The screenshots of an app: the locales to run, the shots to take in each.
///
/// ```swift
/// let plan = ScreenshotPlan(locales: [.enUS, .frFR], shots: [
///     Shot("home", route: .home(cue: "3")),
///     Shot("home-landscape", route: .home(cue: "3"), orientation: .landscape, devices: .pad),
/// ])
/// ```
public struct ScreenshotPlan<Route: Codable & Sendable>: Sendable {

    /// The locales to run, in order.
    public var locales: [DemoLocale]

    /// The shots to take in each locale, in order; the order gives the file names' index.
    public var shots: [Shot<Route>]

    /// The instant the demo content is dated from in every shot, the system clock when `nil`.
    public var fixedTime: Date?

    /// The identifier of the catalog the app seeds for the shots, `nil` for its own demo
    /// content — a set authored for the screenshots, say, fuller than the one a newcomer
    /// explores. The app resolves the identifier to its catalog (see `DemoLaunch.catalog`).
    public var catalog: String?

    /// The name of the environment the shots play in (see `DemoCatalog.makeEnvironment`),
    /// `nil` for the catalog's own; a shot may name its own over it.
    public var environment: String?

    /// Creates a plan.
    ///
    /// - Parameter locales: The locales to run.
    /// - Parameter shots: The shots to take in each locale.
    /// - Parameter fixedTime: The instant the demo content is dated from.
    /// - Parameter catalog: The catalog the app seeds for the shots, `nil` for its own demo
    ///   content; only its `identifier` reaches the app.
    /// - Parameter environment: The name of the environment the shots play in, `nil` for the
    ///   catalog's own.
    public init(locales: [DemoLocale], shots: [Shot<Route>], fixedTime: Date? = nil, catalog: (any DemoCatalog)? = nil, environment: String? = nil) {
        self.init(locales: locales, shots: shots, fixedTime: fixedTime, catalogIdentifier: catalog?.identifier, environment: environment)
    }

    /// Creates a plan naming its catalog, for a catalog the test bundle can't link.
    ///
    /// - Parameter locales: The locales to run.
    /// - Parameter shots: The shots to take in each locale.
    /// - Parameter fixedTime: The instant the demo content is dated from.
    /// - Parameter catalogIdentifier: The identifier of the catalog the app seeds, `nil` for
    ///   its own demo content.
    /// - Parameter environment: The name of the environment the shots play in, `nil` for the
    ///   catalog's own.
    public init(locales: [DemoLocale], shots: [Shot<Route>], fixedTime: Date? = nil, catalogIdentifier: String?, environment: String? = nil) {
        self.locales = locales
        self.shots = shots
        self.fixedTime = fixedTime
        self.catalog = catalogIdentifier
        self.environment = environment
    }

    /// The shots taken on a device family, with their 1-based index in the plan (the index
    /// is the plan's, so a shot keeps its number whatever the device skips).
    ///
    /// - Parameter family: The device the run is on.
    /// - Parameter appearance: Keeps only the shots of an appearance, every one when `nil`.
    public func shots(for family: DeviceFamilies, appearance: DemoAppearance? = nil) -> [(index: Int, shot: Shot<Route>)] {
        shots.enumerated().compactMap { offset, shot in
            guard shot.devices.contains(family) else { return nil }
            if let appearance, shot.appearance != appearance { return nil }
            return (offset + 1, shot)
        }
    }

    /// The launch descriptor of a shot in a locale.
    ///
    /// - Parameter shot: The shot.
    /// - Parameter locale: The locale.
    public func launch(for shot: Shot<Route>, in locale: DemoLocale) -> DemoLaunch<Route> {
        DemoLaunch(locale: locale, route: shot.route, fixedTime: fixedTime, orientation: shot.orientation, appearance: shot.appearance, catalog: catalog, environment: shot.environment ?? environment)
    }
}
