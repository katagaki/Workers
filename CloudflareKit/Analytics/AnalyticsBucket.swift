import Foundation

public enum AnalyticsBucket: Sendable {
    case hour
    case day

    public var component: Calendar.Component {
        switch self {
        case .hour: .hour
        case .day: .day
        }
    }

    // Daily analytics are UTC days, so each one is shown as the same calendar day in local time.
    public func start(of date: Date, in calendar: Calendar = .current) -> Date {
        switch self {
        case .hour:
            return calendar.dateInterval(of: .hour, for: date)?.start ?? date
        case .day:
            var utcCalendar = Calendar(identifier: .gregorian)
            utcCalendar.timeZone = .gmt
            var localCalendar = Calendar(identifier: .gregorian)
            localCalendar.timeZone = calendar.timeZone
            let day = utcCalendar.dateComponents([.year, .month, .day], from: date)
            return localCalendar.date(from: day) ?? date
        }
    }
}
