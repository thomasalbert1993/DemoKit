import Foundation

/// A set of demo content the app knows how to persist.
///
/// The catalog is storage-agnostic: it produces plain values for a locale and a clock, and
/// the app maps them into its own store (Core Data, SwiftData, files…). The `Content` type
/// is the app's, typically a tree of structs whose texts are `LocalizedText`s.
///
/// ```swift
/// struct ConcertCatalog: DemoCatalog {
///     let identifier = "liveedit.concert"
///     let version = 1
///     func makeContent(locale: Locale, clock: DemoClock) -> DemoContent { … }
/// }
/// ```
public protocol DemoCatalog: Sendable {

    /// The values the app maps into its store.
    associatedtype Content: Sendable

    /// A stable key of the content set, stamped on what was seeded from it so the app knows
    /// which catalog a demo came from.
    var identifier: String { get }

    /// Bumped whenever the authored content changes, so the app can offer (or force) a
    /// re-seed of a demo built from an older version.
    var version: Int { get }

    /// Builds the content for a locale, dated by a clock.
    ///
    /// - Parameter locale: The locale the texts are resolved for.
    /// - Parameter clock: Where the content's dates come from.
    func makeContent(locale: Locale, clock: DemoClock) -> Content
}
