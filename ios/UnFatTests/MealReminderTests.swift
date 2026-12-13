import Foundation
import Testing
@testable import UnFat

struct MealReminderTests {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }

    private func date(_ day: Int, _ hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 1, day: day, hour: hour))!
    }

    @Test func firesTodayWhenNothingLoggedAndTimeAhead() {
        #expect(MealReminder.nextFire(hour: 20, hasLoggedToday: false, now: date(5, 12), calendar: calendar) == date(5, 20))
    }

    @Test func movesToTomorrowWhenAlreadyLogged() {
        #expect(MealReminder.nextFire(hour: 20, hasLoggedToday: true, now: date(5, 12), calendar: calendar) == date(6, 20))
    }

    @Test func movesToTomorrowWhenTimePassed() {
        #expect(MealReminder.nextFire(hour: 20, hasLoggedToday: false, now: date(5, 21), calendar: calendar) == date(6, 20))
    }
}
