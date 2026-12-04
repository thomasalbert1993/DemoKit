import Foundation

/// Where "now" comes from while demo content is built: the system clock, or a fixed instant
/// so creation dates, "edited 2 hours ago" labels and timelines read the same on every run.
///
/// ```swift
/// let clock: DemoClock = .fixed(hour: 9, minute: 41)
/// let createdAt = clock.date(daysAgo: 12)
/// let updatedAt = clock.date(minutesAgo: 95)
/// ```
public struct DemoClock: Sendable {

    /// The current instant.
    public let now: @Sendable () -> Date

    /// Creates a clock from the closure that gives its current instant.
    ///
    /// - Parameter now: The current instant, called on every read.
    public init(now: @escaping @Sendable () -> Date) {
        self.now = now
    }

    /// The system clock.
    public static let system = DemoClock { Date() }

    /// A clock stopped at an instant.
    ///
    /// - Parameter date: The instant every read returns.
    public static func fixed(_ date: Date) -> DemoClock {
        DemoClock { date }
    }

    /// A clock stopped at a time of day.
    ///
    /// - Parameter hour: The hour, 0 to 23.
    /// - Parameter minute: The minute, 0 to 59.
    /// - Parameter day: The day the time is set on, today by default.
    /// - Parameter calendar: The calendar (and time zone) the time is read in, the current
    ///   one by default.
    public static func fixed(hour: Int, minute: Int, on day: Date = Date(), calendar: Calendar = .current) -> DemoClock {
        let date = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        return fixed(date)
    }

    /// The instant a number of minutes before now.
    ///
    /// - Parameter minutes: How many minutes back.
    public func date(minutesAgo minutes: Double) -> Date {
        now().addingTimeInterval(-minutes * 60)
    }

    /// The instant a number of hours before now.
    ///
    /// - Parameter hours: How many hours back.
    public func date(hoursAgo hours: Double) -> Date {
        now().addingTimeInterval(-hours * 3600)
    }

    /// The instant a number of days before now.
    ///
    /// - Parameter days: How many days back.
    public func date(daysAgo days: Double) -> Date {
        now().addingTimeInterval(-days * 86_400)
    }
}
