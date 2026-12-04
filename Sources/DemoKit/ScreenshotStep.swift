import Foundation

/// A gesture the runner plays on the app once its route is on screen, before the capture:
/// what a user does to reach the state the screenshot shows — open a popover, tap a row,
/// type a search. The app's state (the project, the scene, the playhead) comes from the
/// route; the gestures come from here.
///
/// Elements are found by accessibility identifier (see `View.demoControl(_:)`); every step
/// waits for its element to exist, up to the shot's `stepTimeout`.
///
/// ```swift
/// Shot("network-status", route: .home(cue: "3"), steps: [
///     .tap(Control.homeNetworkState),
///     .waitFor(Control.networkStatusPopover),
/// ])
/// ```
public enum ScreenshotStep: Codable, Hashable, Sendable {

    /// Taps the element.
    case tap(id: String)

    /// Presses the element for a duration, in seconds.
    case longPress(id: String, seconds: Double)

    /// Swipes on the element.
    case swipe(id: String, direction: SwipeDirection)

    /// Types text into the element, after tapping it.
    case type(text: String, into: String)

    /// Waits for the element to exist — a popover or a sheet opened by the step before.
    case waitFor(id: String)

    /// Waits for a duration, in seconds — the last resort, for an animation nothing reports.
    case wait(seconds: Double)

    /// The identifier the step acts on, `nil` for a plain wait.
    public var elementIdentifier: String? {
        switch self {
            case .tap(let id), .longPress(let id, _), .swipe(let id, _), .waitFor(let id): id
            case .type(_, let into): into
            case .wait: nil
        }
    }
}

/// A swipe's direction.
public enum SwipeDirection: String, Codable, Hashable, Sendable {
    case up, down, left, right
}

extension ScreenshotStep {

    /// Taps the control.
    public static func tap(_ control: some RawRepresentable<String>) -> ScreenshotStep {
        .tap(id: control.rawValue)
    }

    /// Presses the control for a duration, in seconds.
    public static func longPress(_ control: some RawRepresentable<String>, seconds: Double = 1) -> ScreenshotStep {
        .longPress(id: control.rawValue, seconds: seconds)
    }

    /// Swipes on the control.
    public static func swipe(_ control: some RawRepresentable<String>, _ direction: SwipeDirection) -> ScreenshotStep {
        .swipe(id: control.rawValue, direction: direction)
    }

    /// Types text into the control.
    public static func type(_ text: String, into control: some RawRepresentable<String>) -> ScreenshotStep {
        .type(text: text, into: control.rawValue)
    }

    /// Waits for the control to exist.
    public static func waitFor(_ control: some RawRepresentable<String>) -> ScreenshotStep {
        .waitFor(id: control.rawValue)
    }
}

#if canImport(SwiftUI)
import SwiftUI

extension View {

    /// Names this control for the screenshot steps: its accessibility identifier, from a
    /// raw-string enum the app and its UI test bundle share.
    ///
    /// - Parameter control: The control's name.
    public func demoControl(_ control: some RawRepresentable<String>) -> some View {
        accessibilityIdentifier(control.rawValue)
    }

    /// Names this container for the screenshot steps — a popover, a sheet, a card: a view
    /// that isn't an accessibility element itself gets one, keeping its children reachable.
    ///
    /// - Parameter control: The container's name.
    public func demoContainer(_ control: some RawRepresentable<String>) -> some View {
        accessibilityElement(children: .contain)
            .accessibilityIdentifier(control.rawValue)
    }
}
#endif
