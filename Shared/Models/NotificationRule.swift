import Foundation

public enum ThresholdKind: String, Codable, CaseIterable, Sendable {
    case percentage
    case absoluteSteps
}

public struct ConditionalReminderRule: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var title: String
    public var hour: Int
    public var minute: Int
    public var thresholdKind: ThresholdKind
    public var thresholdValue: Int
    public var isEnabled: Bool

    public init(
        id: UUID = UUID(),
        title: String,
        hour: Int,
        minute: Int,
        thresholdKind: ThresholdKind,
        thresholdValue: Int,
        isEnabled: Bool = true
    ) {
        self.id = id
        self.title = title
        self.hour = hour
        self.minute = minute
        self.thresholdKind = thresholdKind
        self.thresholdValue = thresholdValue
        self.isEnabled = isEnabled
    }

    public func requiredSteps(for dailyGoal: Int) -> Int {
        switch thresholdKind {
        case .percentage:
            return max(0, Int((Double(max(0, dailyGoal)) * Double(max(0, thresholdValue)) / 100.0).rounded()))
        case .absoluteSteps:
            return max(0, thresholdValue)
        }
    }
}

public struct NotificationSettings: Codable, Equatable, Sendable {
    public var customRules: [ConditionalReminderRule]
    public var streakDangerEnabled: Bool
    public var streakDangerHour: Int
    public var streakDangerMinute: Int
    public var dailyGoalCongratsEnabled: Bool
    public var goldGoalCongratsEnabled: Bool

    public init(
        customRules: [ConditionalReminderRule],
        streakDangerEnabled: Bool = true,
        streakDangerHour: Int = 20,
        streakDangerMinute: Int = 30,
        dailyGoalCongratsEnabled: Bool = true,
        goldGoalCongratsEnabled: Bool = true
    ) {
        self.customRules = customRules
        self.streakDangerEnabled = streakDangerEnabled
        self.streakDangerHour = streakDangerHour
        self.streakDangerMinute = streakDangerMinute
        self.dailyGoalCongratsEnabled = dailyGoalCongratsEnabled
        self.goldGoalCongratsEnabled = goldGoalCongratsEnabled
    }

    public static var defaultSettings: NotificationSettings {
        let defaultRuleID = UUID(uuidString: "00000000-0000-0000-0000-000000001600")!
        return NotificationSettings(
            customRules: [
                ConditionalReminderRule(
                    id: defaultRuleID,
                    title: "Objectif mi-parcours",
                    hour: 16,
                    minute: 0,
                    thresholdKind: .percentage,
                    thresholdValue: 50,
                    isEnabled: true
                )
            ],
            streakDangerEnabled: true,
            streakDangerHour: 20,
            streakDangerMinute: 30,
            dailyGoalCongratsEnabled: true,
            goldGoalCongratsEnabled: true
        )
    }
}
