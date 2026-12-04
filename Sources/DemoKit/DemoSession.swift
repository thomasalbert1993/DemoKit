import Foundation
import Observation

/// What happens when a feature is attempted through a `DemoSession`.
public enum DemoGateDecision<Feature: Hashable & Sendable>: Hashable, Sendable {

    /// The feature runs: the session is inactive, or doesn't restrict it.
    case allowed

    /// The feature is withheld by the active demo.
    case blocked(Feature)

    /// Whether the feature runs.
    public var isAllowed: Bool {
        if case .allowed = self { return true }
        return false
    }
}

/// The demo state of an app: active while a demo context (a demo project, a sample
/// document…) is on screen, with the features the demo withholds.
///
/// The session decides, and reports; it shows nothing. The app routes `onBlocked` to its
/// own presenter (a toast, an alert with a "Sign in" button…).
///
/// ```swift
/// enum DemoFeature: Hashable { case cloudSync, serverConnection }
///
/// let session = DemoSession<DemoFeature>(restrictedFeatures: [.cloudSync, .serverConnection])
/// session.onBlocked = { feature in presenter.show(feature) }
/// session.activate(context: project.id)
///
/// session.perform(.serverConnection) {
///     connect(to: server)          // not run while the demo is active
/// }
/// ```
@Observable
@MainActor
public final class DemoSession<Feature: Hashable & Sendable> {

    /// Whether a demo context is active.
    public private(set) var isActive = false

    /// The key of the active context (the demo project's id), `nil` when inactive.
    public private(set) var context: String?

    /// The features blocked while a context is active.
    public var restrictedFeatures: Set<Feature>

    /// Told of every blocked attempt, so the app can explain and offer a way out.
    @ObservationIgnored
    public var onBlocked: (@MainActor (Feature) -> Void)?

    /// Creates an inactive session.
    ///
    /// - Parameter restrictedFeatures: The features blocked while a context is active.
    /// - Parameter onBlocked: Told of every blocked attempt.
    public init(restrictedFeatures: Set<Feature> = [], onBlocked: (@MainActor (Feature) -> Void)? = nil) {
        self.restrictedFeatures = restrictedFeatures
        self.onBlocked = onBlocked
    }

    /// Activates the session for a context.
    ///
    /// - Parameter context: The key of what is on screen (the demo project's id).
    public func activate(context: String) {
        self.context = context
        isActive = true
    }

    /// Deactivates the session: everything is allowed again.
    public func deactivate() {
        context = nil
        isActive = false
    }

    /// Whether a feature runs: the session is inactive, or doesn't restrict it.
    ///
    /// - Parameter feature: The feature about to run.
    public func isAllowed(_ feature: Feature) -> Bool {
        !isActive || !restrictedFeatures.contains(feature)
    }

    /// Decides for a feature; a blocked one is reported to `onBlocked`.
    ///
    /// - Parameter feature: The feature about to run.
    @discardableResult
    public func attempt(_ feature: Feature) -> DemoGateDecision<Feature> {
        guard isAllowed(feature) else {
            onBlocked?(feature)
            return .blocked(feature)
        }
        return .allowed
    }

    /// Runs an action when its feature is allowed, reports otherwise.
    ///
    /// - Parameter feature: The feature the action belongs to.
    /// - Parameter action: What to run when allowed.
    ///
    /// - Returns: Whether the action ran.
    @discardableResult
    public func perform(_ feature: Feature, _ action: () throws -> Void) rethrows -> Bool {
        guard attempt(feature).isAllowed else { return false }
        try action()
        return true
    }
}
