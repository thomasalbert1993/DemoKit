import Foundation

/// What a demo or screenshot run does to the process so the device's data and the motion
/// stay out of the capture.
public enum DemoRun {

    /// An empty `UserDefaults` suite for the run: whatever a previous run left is removed
    /// first, so no last-opened item, token or setting carries over. `.standard` if the suite
    /// can't be created.
    ///
    /// - Parameter suiteName: The suite's name ("app.example.screenshots").
    public static func throwawayDefaults(suiteName: String) -> UserDefaults {
        UserDefaults.standard.removePersistentDomain(forName: suiteName)
        return UserDefaults(suiteName: suiteName) ?? .standard
    }
}

#if canImport(UIKit) && !os(watchOS)
import UIKit

extension DemoRun {

    /// Turns UIKit's animations off for the process: a capture lands on the final layout, not
    /// mid-transition.
    @MainActor
    public static func disableAnimations() {
        UIView.setAnimationsEnabled(false)
    }
}
#endif
