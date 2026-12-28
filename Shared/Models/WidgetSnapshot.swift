import Foundation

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
    public var lastUpdated: Date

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
        self.lastUpdated = lastUpdated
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
            usedJokerToday: false
        )
    }
}
