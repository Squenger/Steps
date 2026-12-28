import Foundation

public struct UserGoals: Codable, Equatable, Sendable {
    public var dailyGoal: Int
    public var goldGoal: Int
    public var weeklyAverageGoal: Int
    public var weeklyJokerLimit: Int

    public static let defaultGoals = UserGoals()

    public init(
        dailyGoal: Int = 10_000,
        goldGoal: Int = 15_000,
        weeklyAverageGoal: Int = 10_000,
        weeklyJokerLimit: Int = 1
    ) {
        self.dailyGoal = dailyGoal
        self.goldGoal = goldGoal
        self.weeklyAverageGoal = weeklyAverageGoal
        self.weeklyJokerLimit = weeklyJokerLimit
    }
}
