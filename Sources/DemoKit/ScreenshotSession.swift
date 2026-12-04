import Foundation

/// A route a screenshot run asks for: what the app shows, and the screen the capture ends on.
///
/// The screen is what a view declares about itself with `View.demoScreen(_:)`; the route maps
/// to one so the session knows which appearance means the route is applied:
///
/// ```swift
/// enum Route: DemoRoute {
///     case projectsList
///     case home(cue: String)
///     case editor(cue: String)
///
///     var screen: Screen {
///         switch self {
///             case .projectsList: .projectsList
///             case .home: .home
///             case .editor: .editor
///         }
///     }
///     enum Screen: Hashable, Sendable { case projectsList, home, editor }
///     typealias Environment = Connectivity      // what a run may play in, typed; omit for none
///     typealias Control = AppControl            // what the steps tap, typed; omit for none
/// }
/// ```
public protocol DemoRoute: Codable, Hashable, Sendable {

    /// The screens the routes end on.
    associatedtype Screen: Hashable & Sendable

    /// The world a run plays in (see `DemoCatalog.Environment`), travelling whole in the
    /// launch so a plan or a shot sets it as a value: `environment: .offline`. None by default.
    associatedtype Environment: Codable & Hashable & Sendable = NoDemoEnvironment

    /// The controls the shots' steps act on (see `ScreenshotStep`). None by default.
    associatedtype Control: DemoControl = NoDemoControl

    /// The screen the capture shows once the route is applied.
    var screen: Screen { get }
}

/// The environment of a route that has none.
public struct NoDemoEnvironment: Codable, Hashable, Sendable {
    public init() {}
}

/// What a process launch said about a screenshot run.
public enum LaunchDetection<Route: DemoRoute>: Sendable {

    /// A normal launch.
    case none

    /// A screenshot run.
    case launch(DemoLaunch<Route>)

    /// A launch argument asking for a run, that couldn't be read: a normal launch, and why.
    case unreadable(String)

    /// The run's launch, `nil` otherwise.
    public var launch: DemoLaunch<Route>? {
        if case .launch(let launch) = self { return launch }
        return nil
    }

    /// Why the launch argument couldn't be read, `nil` otherwise.
    public var error: String? {
        if case .unreadable(let error) = self { return error }
        return nil
    }
}

extension DemoLaunch {

    /// Reads what a launch said: the descriptor when its argument (or environment variable)
    /// holds one, the reason when it can't be read, nothing in a normal launch.
    ///
    /// - Parameter arguments: The process arguments.
    /// - Parameter environment: The process environment.
    /// - Parameter isTestHost: Whether the process hosts a unit test bundle — never a run then:
    ///   a scheme carrying the argument would otherwise turn every test into one.
    public static func detect(
        arguments: [String] = ProcessInfo.processInfo.arguments,
        environment: [String: String] = ProcessInfo.processInfo.environment,
        isTestHost: Bool = NSClassFromString("XCTestCase") != nil
    ) -> LaunchDetection<Route> {
        guard !isTestHost, isPresent(arguments: arguments, environment: environment) else {
            return .none
        }
        let encoded: String
        if let index = arguments.firstIndex(of: argumentName), arguments.indices.contains(index + 1) {
            encoded = arguments[index + 1]
        }
        else if let value = environment[environmentName] {
            encoded = value
        }
        else {
            return .unreadable("\(argumentName) carries no value")
        }
        do {
            return .launch(try decode(encoded))
        }
        catch {
            return .unreadable("\(argumentName) can't be read: \(error)")
        }
    }
}

/// A screenshot run, from the app's side: the launch the UI test asked for, and the moment the
/// capture may be taken.
///
/// The marker goes up when two things happened, in any order: the app told the session its
/// demo content is in place (`contentDidLoad()`), and the route's screen appeared (a view
/// declaring itself with `View.demoScreen(_:)`). Any other screen's appearance is ignored, so a
/// screen a route passes through on its way to a modal never reports in the modal's place.
///
/// ```swift
/// // At launch
/// let session = ScreenshotSession(launch: launch)
/// seedDemo(clock: session.clock, locale: session.locale)
/// session.contentDidLoad()
///
/// // In the views
/// HomeView().demoScreen(Route.Screen.home, extraDelay: 0.7)
/// ```
@MainActor
public final class ScreenshotSession<Route: DemoRoute>: DemoScreenReporting {

    /// What the UI test asked.
    public let launch: DemoLaunch<Route>

    /// What the app shows once ready.
    public var route: Route { launch.route }

    /// The clock the demo content is dated with: stopped at the run's fixed time, else the
    /// system's.
    public var clock: DemoClock { launch.clock }

    /// The locale the demo content is resolved for, the run's.
    public var locale: Locale { launch.locale.locale }

    /// The identifier of the catalog to seed, `nil` for the app's own demo content.
    public var catalog: String? { launch.catalog }

    /// The environment to play in, `nil` for the catalog's own.
    public var environment: Route.Environment? { launch.environment }

    /// How long every screen is left to settle before the marker goes up, on top of a
    /// screen's own extra delay.
    public var settleDelay: TimeInterval = 0.8

    /// Told when the marker goes up, for the logs.
    public var onReady: (@MainActor (Route) -> Void)?

    /// Whether the marker is up or about to be.
    public private(set) var isReady = false

    /// Creates the session and makes it the one the views report to.
    ///
    /// - Parameter launch: What the UI test asked.
    public init(launch: DemoLaunch<Route>) {
        self.launch = launch
        DemoScreens.current = self
    }

    /// Tells the session the demo content is in place: the screens showing it can be
    /// captured. A screen that appeared before is captured now.
    public func contentDidLoad() {
        isContentLoaded = true
        raiseMarkerIfReady()
    }

    /// A screen reports it appeared. When it is the route's, the marker goes up once the
    /// content is in place and the layout had time to settle; the first report wins.
    ///
    /// - Parameter screen: The screen reporting.
    /// - Parameter extraDelay: Seconds added to `settleDelay`, for content that lands after the
    ///   appearance (a lazy list scrolling to its target).
    public func didShow(_ screen: Route.Screen, extraDelay: TimeInterval = 0) {
        guard screen == route.screen, shownDelay == nil else { return }
        shownDelay = settleDelay + extraDelay
        raiseMarkerIfReady()
    }

    public func didShow(_ screen: AnyHashable, extraDelay: TimeInterval) {
        guard let screen = screen.base as? Route.Screen else { return }
        didShow(screen, extraDelay: extraDelay)
    }


    //---------------
    // MARK: Private
    //---------------

    private var isContentLoaded = false
    private var shownDelay: TimeInterval?

    private func raiseMarkerIfReady() {
        guard isContentLoaded, let shownDelay, !isReady else { return }
        isReady = true
        let route = route
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(shownDelay))
            DemoReady.markReady(value: "\(route)")
            self?.onReady?(route)
        }
    }
}

/// What the views report their appearance to, whatever the route type.
@MainActor
public protocol DemoScreenReporting: AnyObject {

    /// A screen reports it appeared.
    ///
    /// - Parameter screen: The screen, as the view declared it.
    /// - Parameter extraDelay: Seconds added to the settle delay.
    func didShow(_ screen: AnyHashable, extraDelay: TimeInterval)
}

/// The session the views report to, `nil` outside a screenshot run.
@MainActor
public enum DemoScreens {

    /// The current session, set when one is created.
    public internal(set) static var current: (any DemoScreenReporting)?
}

#if canImport(SwiftUI)
import SwiftUI

extension View {

    /// Declares the screen this view is, for the screenshot runs: when it appears, the current
    /// `ScreenshotSession` is told — and raises the ready marker if the run's route ends on
    /// this screen. Nothing happens outside a run.
    ///
    /// - Parameter screen: The screen this view is, a `Route.Screen` value.
    /// - Parameter extraDelay: Seconds added to the session's settle delay before the marker
    ///   goes up — for a screen whose content lands after it appears (a lazy list scrolling to
    ///   its target, a popover anchoring to its toolbar).
    /// - Parameter isEnabled: Whether this instance counts as the screen; `false` for a copy
    ///   shown as a preview, say.
    public func demoScreen<Screen: Hashable & Sendable>(_ screen: Screen, extraDelay: TimeInterval? = nil, isEnabled: Bool = true) -> some View {
        modifier(DemoScreenModifier(screen: AnyHashable(screen), extraDelay: extraDelay ?? 0, isEnabled: isEnabled))
    }
}

/// Reports a screen's appearance to the current session.
private struct DemoScreenModifier: ViewModifier {

    let screen: AnyHashable
    let extraDelay: TimeInterval
    let isEnabled: Bool

    func body(content: Content) -> some View {
        content.onAppear {
            guard isEnabled else { return }
            DemoScreens.current?.didShow(screen, extraDelay: extraDelay)
        }
    }
}
#endif
