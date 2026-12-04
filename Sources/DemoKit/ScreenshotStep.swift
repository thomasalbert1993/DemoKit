import Foundation

/// A control a screenshot step acts on, by accessibility identifier: an enum of the app's,
/// shared with its UI test bundle, whose cases may carry a parameter.
///
/// ```swift
/// enum Control: DemoControl {
///     case networkState
///     case serverRow(id: String)
///
///     var key: String {
///         switch self {
///             case .networkState: "home.toolbar.networkState"
///             case .serverRow(let id): "home.networkStatus.server.\(id)"
///         }
///     }
/// }
/// ```
public protocol DemoControl: Hashable, Sendable {

    /// The accessibility identifier the view carries (see `View.demoControl(_:)`).
    var key: String { get }
}

/// The control type of a route whose shots play no gesture.
public struct NoDemoControl: DemoControl {
    public var key: String { "" }
    public init() {}
}

/// A gesture the runner plays on the app once its route is on screen, before the capture:
/// what a user does to reach the state the screenshot shows — open a popover, tap a row,
/// type a search. The app's state (the project, the scene, the playhead) comes from the
/// route; the gestures come from here.
///
/// Every step waits for its control to exist, up to the shot's `stepTimeout`. The control type
/// is the route's (`DemoRoute.Control`), so a shot writes its steps as `.tap(.networkState)`.
///
/// ```swift
/// Shot("network-status", route: .home(cue: "3"), steps: [
///     .tap(.networkState),
///     .waitFor(.networkStatusPopover),
/// ])
/// ```
public enum ScreenshotStep<Control: DemoControl>: Hashable, Sendable {

    /// Taps the control.
    case tap(Control)

    /// Presses the control for a duration, in seconds.
    case longPress(Control, seconds: Double)

    /// Swipes on the control.
    case swipe(Control, SwipeDirection)

    /// Types text into the control, after tapping it.
    case type(String, into: Control)

    /// Waits for the control to exist — a popover or a sheet opened by the step before.
    case waitFor(Control)

    /// Waits for a duration, in seconds — the last resort, for an animation nothing reports.
    case wait(seconds: Double)

    /// Presses the control for a second.
    public static func longPress(_ control: Control) -> ScreenshotStep {
        .longPress(control, seconds: 1)
    }

    /// The control the step acts on, `nil` for a plain wait.
    public var control: Control? {
        switch self {
            case .tap(let control), .longPress(let control, _), .swipe(let control, _), .waitFor(let control): control
            case .type(_, let control): control
            case .wait: nil
        }
    }
}

/// A swipe's direction.
public enum SwipeDirection: String, Codable, Hashable, Sendable {
    case up, down, left, right
}

#if canImport(SwiftUI)
import SwiftUI

extension View {

    /// Names this control for the screenshot steps: its accessibility identifier is the
    /// control's `key`.
    ///
    /// - Parameter control: The control's name.
    public func demoControl(_ control: some DemoControl) -> some View {
        accessibilityIdentifier(control.key)
    }

    /// Names this container for the screenshot steps — a popover, a sheet, a card: a view
    /// that isn't an accessibility element itself gets one, keeping its children reachable.
    ///
    /// - Parameter control: The container's name.
    public func demoContainer(_ control: some DemoControl) -> some View {
        accessibilityElement(children: .contain)
            .accessibilityIdentifier(control.key)
    }
}
#endif
