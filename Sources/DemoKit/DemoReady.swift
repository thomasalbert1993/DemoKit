import Foundation

/// The signal an app sends once a screenshot route is applied and laid out: an accessibility
/// element the UI test waits for before it captures the screen.
///
/// Two ways to raise it: `markReady(value:)`, a window of its own above everything (the one
/// to use when the app's content lives under sheets and covers, which the UI test hierarchy
/// may prune), or `View.demoReadyMarker(_:value:)` inside a SwiftUI hierarchy.
public enum DemoReady {

    /// The accessibility identifier of the marker, the one the runner waits for.
    public static let identifier = "demo.ready"
}

#if canImport(UIKit) && !os(watchOS)
import UIKit

extension DemoReady {

    /// The marker's window, kept so a later route can update its value or take it down.
    @MainActor
    private static var window: UIWindow?

    /// Raises the marker: a one-point window above the status bar holding one accessibility
    /// element. Transparent, so it never shows in the capture.
    ///
    /// - Parameter value: What the marker tells about, the route's name, readable by the
    ///   runner as the element's value.
    /// - Parameter scene: The scene to attach the window to, the first connected one when `nil`.
    @MainActor
    public static func markReady(value: String, in scene: UIWindowScene? = nil) {
        guard let scene = scene ?? UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else {
            return
        }
        let window = self.window ?? makeWindow(in: scene)
        window.rootViewController?.view.accessibilityValue = value
        window.isHidden = false
        self.window = window
    }

    /// Takes the marker down, before a route that needs the app to report again.
    @MainActor
    public static func reset() {
        window?.isHidden = true
        window = nil
    }

    @MainActor
    private static func makeWindow(in scene: UIWindowScene) -> UIWindow {
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 1, height: 1)
        #if os(tvOS)
        window.windowLevel = .alert + 1
        #else
        window.windowLevel = .statusBar + 1
        #endif
        window.backgroundColor = .clear
        window.isUserInteractionEnabled = false
        // Accessibility prunes fully transparent views: barely visible, over a clear background.
        window.alpha = 0.011
        let controller = UIViewController()
        controller.view.backgroundColor = .clear
        controller.view.isAccessibilityElement = true
        controller.view.accessibilityIdentifier = identifier
        controller.view.accessibilityLabel = identifier
        controller.view.accessibilityTraits = .staticText
        window.rootViewController = controller
        return window
    }
}
#else
extension DemoReady {

    /// No window to raise on this platform: nothing happens. `View.demoReadyMarker` is the way.
    ///
    /// - Parameter value: What the marker tells about.
    @MainActor
    public static func markReady(value: String) {}
}
#endif

#if canImport(SwiftUI)
import SwiftUI

extension View {

    /// Raises the ready marker inside this view's hierarchy while `isReady` is true.
    ///
    /// Meant for apps whose content isn't under a sheet or a cover; see `DemoReady`.
    ///
    /// - Parameter isReady: Whether the route is applied and laid out.
    /// - Parameter value: What the marker tells about, the route's name.
    public func demoReadyMarker(_ isReady: Bool, value: String = "") -> some View {
        overlay(alignment: .topLeading) {
            if isReady {
                Color.clear
                    .frame(width: 1, height: 1)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(DemoReady.identifier)
                    .accessibilityValue(value)
                    .accessibilityIdentifier(DemoReady.identifier)
            }
        }
    }
}
#endif
