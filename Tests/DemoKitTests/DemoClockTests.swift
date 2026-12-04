import Foundation
import Testing
@testable import DemoKit

struct DemoClockTests {

    @Test func fixedClockIsStable() {
        let instant = Date(timeIntervalSince1970: 1_000_000)
        let clock = DemoClock.fixed(instant)
        #expect(clock.now() == instant)
        #expect(clock.now() == instant)
    }

    @Test func fixedTimeOfDayReadsInTheGivenCalendar() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Paris"))
        let day = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 4)))

        let clock = DemoClock.fixed(hour: 9, minute: 41, on: day, calendar: calendar)
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: clock.now())
        #expect(components.year == 2026)
        #expect(components.month == 12)
        #expect(components.day == 4)
        #expect(components.hour == 9)
        #expect(components.minute == 41)
        #expect(components.second == 0)
    }

    @Test func relativeDatesCountBackFromNow() {
        let instant = Date(timeIntervalSince1970: 1_000_000)
        let clock = DemoClock.fixed(instant)
        #expect(clock.date(minutesAgo: 95) == instant.addingTimeInterval(-95 * 60))
        #expect(clock.date(hoursAgo: 2) == instant.addingTimeInterval(-7200))
        #expect(clock.date(daysAgo: 12) == instant.addingTimeInterval(-12 * 86_400))
    }

    @Test func systemClockFollowsTime() {
        let before = Date()
        let now = DemoClock.system.now()
        #expect(now >= before)
        #expect(now.timeIntervalSince(before) < 5)
    }
}
