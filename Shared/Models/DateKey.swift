import Foundation

public enum DateKey {
    public static var isoCalendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2 // Monday
        cal.minimumDaysInFirstWeek = 4
        cal.timeZone = Calendar.current.timeZone
        cal.locale = Locale(identifier: "fr_FR")
        return cal
    }

    public static func string(from date: Date, calendar: Calendar = isoCalendar) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        let year = components.year ?? 1970
        let month = components.month ?? 1
        let day = components.day ?? 1
        return String(format: "%04d-%02d-%02d", year, month, day)
    }

    public static func date(from key: String, calendar: Calendar = isoCalendar) -> Date? {
        let parts = key.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3,
              parts[0].count == 4,
              parts[1].count == 2,
              parts[2].count == 2,
              parts.allSatisfy({ $0.allSatisfy { $0.isASCII && $0.isNumber } }),
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2]) else {
            return nil
        }

        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        guard let rawDate = calendar.date(from: components) else {
            return nil
        }

        let roundTrip = calendar.dateComponents([.year, .month, .day], from: rawDate)
        guard roundTrip.year == year,
              roundTrip.month == month,
              roundTrip.day == day else {
            return nil
        }
        return calendar.startOfDay(for: rawDate)
    }

    public static func startOfDay(for date: Date, calendar: Calendar = isoCalendar) -> Date {
        calendar.startOfDay(for: date)
    }

    public static func addingDays(_ days: Int, to key: String, calendar: Calendar = isoCalendar) -> String {
        guard let base = date(from: key, calendar: calendar),
              let shifted = calendar.date(byAdding: .day, value: days, to: base) else {
            return key
        }
        return string(from: shifted, calendar: calendar)
    }

    public static func startOfISOWeek(for date: Date, calendar: Calendar = isoCalendar) -> Date {
        let iso = normalizedISOCalendar(calendar)
        let dayStart = iso.startOfDay(for: date)
        let weekday = iso.component(.weekday, from: dayStart)
        let daysFromMonday = (weekday + 5) % 7
        return iso.date(byAdding: .day, value: -daysFromMonday, to: dayStart) ?? dayStart
    }

    public static func isoWeekIdentifier(for date: Date, calendar: Calendar = isoCalendar) -> String {
        let iso = normalizedISOCalendar(calendar)
        let components = iso.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        let year = components.yearForWeekOfYear ?? iso.component(.year, from: date)
        let week = components.weekOfYear ?? 1
        return String(format: "%04d-W%02d", year, week)
    }

    public static func weekNumber(for date: Date, calendar: Calendar = isoCalendar) -> Int {
        normalizedISOCalendar(calendar).component(.weekOfYear, from: date)
    }

    public static func weekDayKeys(weekOffset: Int, referenceDate: Date, calendar: Calendar = isoCalendar) -> [String] {
        let iso = normalizedISOCalendar(calendar)
        let currentMonday = startOfISOWeek(for: referenceDate, calendar: iso)
        let targetMonday = iso.date(byAdding: .day, value: weekOffset * 7, to: currentMonday) ?? currentMonday
        return (0..<7).map { dayOffset in
            let day = iso.date(byAdding: .day, value: dayOffset, to: targetMonday) ?? targetMonday
            return string(from: day, calendar: iso)
        }
    }

    private static func normalizedISOCalendar(_ calendar: Calendar) -> Calendar {
        var cal = calendar
        cal.firstWeekday = 2
        cal.minimumDaysInFirstWeek = 4
        return cal
    }
}
