#if canImport(SwiftUI)
import SwiftUI

extension View {

    /// Withholds a control while its feature is blocked by the session: the control is dimmed
    /// and its taps go to the session instead, which reports them to `onBlocked`. Free when
    /// the feature is allowed.
    ///
    /// Meant for views that own their action. When an interactor owns it, call
    /// `DemoSession.perform` there instead.
    ///
    /// - Parameter feature: The feature the control triggers.
    /// - Parameter session: The session that decides.
    public func demoGated<Feature: Hashable & Sendable>(_ feature: Feature, in session: DemoSession<Feature>) -> some View {
        modifier(DemoGateModifier(feature: feature, session: session))
    }
}

/// Dims a control and intercepts its taps while its feature is blocked.
private struct DemoGateModifier<Feature: Hashable & Sendable>: ViewModifier {

    let feature: Feature
    let session: DemoSession<Feature>

    func body(content: Content) -> some View {
        let isBlocked = !session.isAllowed(feature)
        content
            .allowsHitTesting(!isBlocked)
            .opacity(isBlocked ? 0.5 : 1)
            .overlay {
                if isBlocked {
                    // A plain, transparent button: it takes the tap on every platform.
                    Button {
                        session.attempt(feature)
                    } label: {
                        Color.clear
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
    }
}
#endif
