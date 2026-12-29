import Foundation

public enum WidgetActiveStreak: Equatable, Sendable {
    case none
    case standard(days: Int)
    case gold(days: Int)

    public var days: Int {
        switch self {
        case .none: return 0
        case .standard(let days), .gold(let days): return days
        }
    }

    public var isGold: Bool {
        if case .gold = self { return true }
        return false
    }

    public var labelText: String? {
        switch self {
        case .none:
            return nil
        case .standard(let days):
            return "Série : \(days) \(days > 1 ? "jours" : "jour")"
        case .gold(let days):
            return "Série dorée : \(days) \(days > 1 ? "jours" : "jour")"
        }
    }

    public var compactLabelText: String? {
        switch self {
        case .none:
            return nil
        case .standard(let days):
            return "Série \(days)j"
        case .gold(let days):
            return "Série dorée \(days)j"
        }
    }
}

public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public var dateKey: String
    public var todaySteps: Int
    public var dailyGoal: Int
    public var goldGoal: Int
    public var weeklyAverageGoal: Int
    public var weeklyAverage: Int
    public var dailyStreak: Int
    public var weeklyStreak: Int
    public var jokersRemaining: Int
    public var usedJokerToday: Bool
    public var goldStreak: Int
    public var lastUpdated: Date

    private enum CodingKeys: String, CodingKey {
        case dateKey
        case todaySteps
        case dailyGoal
        case goldGoal
        case weeklyAverageGoal
        case weeklyAverage
        case dailyStreak
        case weeklyStreak
        case jokersRemaining
        case usedJokerToday
        case goldStreak
        case lastUpdated
    }

    public init(
        dateKey: String,
        todaySteps: Int,
        dailyGoal: Int,
        goldGoal: Int,
        weeklyAverageGoal: Int,
        weeklyAverage: Int,
        dailyStreak: Int,
        weeklyStreak: Int,
        jokersRemaining: Int,
        usedJokerToday: Bool,
        goldStreak: Int = 0,
        lastUpdated: Date = Date()
    ) {
        self.dateKey = dateKey
        self.todaySteps = todaySteps
        self.dailyGoal = dailyGoal
        self.goldGoal = goldGoal
        self.weeklyAverageGoal = weeklyAverageGoal
        self.weeklyAverage = weeklyAverage
        self.dailyStreak = dailyStreak
        self.weeklyStreak = weeklyStreak
        self.jokersRemaining = jokersRemaining
        self.usedJokerToday = usedJokerToday
        self.goldStreak = goldStreak
        self.lastUpdated = lastUpdated
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.dateKey = try container.decode(String.self, forKey: .dateKey)
        self.todaySteps = try container.decode(Int.self, forKey: .todaySteps)
        self.dailyGoal = try container.decode(Int.self, forKey: .dailyGoal)
        self.goldGoal = try container.decode(Int.self, forKey: .goldGoal)
        self.weeklyAverageGoal = try container.decode(Int.self, forKey: .weeklyAverageGoal)
        self.weeklyAverage = try container.decode(Int.self, forKey: .weeklyAverage)
        self.dailyStreak = try container.decode(Int.self, forKey: .dailyStreak)
        self.weeklyStreak = try container.decode(Int.self, forKey: .weeklyStreak)
        self.jokersRemaining = try container.decode(Int.self, forKey: .jokersRemaining)
        self.usedJokerToday = try container.decode(Bool.self, forKey: .usedJokerToday)
        // Legacy v1.0–v1.2 snapshots do not include goldStreak.
        self.goldStreak = try container.decodeIfPresent(Int.self, forKey: .goldStreak) ?? 0
        self.lastUpdated = try container.decode(Date.self, forKey: .lastUpdated)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(dateKey, forKey: .dateKey)
        try container.encode(todaySteps, forKey: .todaySteps)
        try container.encode(dailyGoal, forKey: .dailyGoal)
        try container.encode(goldGoal, forKey: .goldGoal)
        try container.encode(weeklyAverageGoal, forKey: .weeklyAverageGoal)
        try container.encode(weeklyAverage, forKey: .weeklyAverage)
        try container.encode(dailyStreak, forKey: .dailyStreak)
        try container.encode(weeklyStreak, forKey: .weeklyStreak)
        try container.encode(jokersRemaining, forKey: .jokersRemaining)
        try container.encode(usedJokerToday, forKey: .usedJokerToday)
        try container.encode(goldStreak, forKey: .goldStreak)
        try container.encode(lastUpdated, forKey: .lastUpdated)
    }

    public var activeStreak: WidgetActiveStreak {
        let safeDaily = max(0, dailyStreak)
        let safeGold = max(0, goldStreak)
        if safeGold >= 2 || (safeGold >= 1 && safeGold >= safeDaily) {
            return .gold(days: safeGold)
        }
        if safeDaily > 0 {
            return .standard(days: safeDaily)
        }
        return .none
    }

    public static var placeholder: WidgetSnapshot {
        WidgetSnapshot(
            dateKey: DateKey.string(from: Date()),
            todaySteps: 7_600,
            dailyGoal: 10_000,
            goldGoal: 15_000,
            weeklyAverageGoal: 10_000,
            weeklyAverage: 10_420,
            dailyStreak: 12,
            weeklyStreak: 2,
            jokersRemaining: 1,
            usedJokerToday: false,
            goldStreak: 0
        )
    }
}
