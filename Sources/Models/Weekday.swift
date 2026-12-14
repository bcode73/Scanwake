import Foundation

/// Raw values map directly to `Calendar` weekday numbers (1 = Sunday ... 7 = Saturday).
enum Weekday: Int, Codable, CaseIterable, Identifiable, Hashable {
    case sunday = 1, monday = 2, tuesday = 3, wednesday = 4, thursday = 5, friday = 6, saturday = 7

    var id: Int { rawValue }

    /// Monday-first display ordering.
    static let ordered: [Weekday] = [.monday, .tuesday, .wednesday, .thursday, .friday, .saturday, .sunday]

    var short: String {
        switch self {
        case .monday:    return "MON"
        case .tuesday:   return "TUE"
        case .wednesday: return "WED"
        case .thursday:  return "THU"
        case .friday:    return "FRI"
        case .saturday:  return "SAT"
        case .sunday:    return "SUN"
        }
    }

    var letter: String { String(short.prefix(1)) }
}

extension Set where Element == Weekday {
    /// Human summary of the repeat schedule.
    var scheduleSummary: String {
        if isEmpty { return "ONCE" }
        if count == 7 { return "EVERY DAY" }
        let weekdays: Set<Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]
        let weekend: Set<Weekday> = [.saturday, .sunday]
        if self == weekdays { return "WEEKDAYS" }
        if self == weekend { return "WEEKENDS" }
        return Weekday.ordered.filter { contains($0) }.map(\.short).joined(separator: " · ")
    }
}
