import Foundation

public struct HourlyStepBucket: Codable, Equatable, Identifiable, Sendable {
    public let hour: Int
    public let steps: Int
    public var id: Int { hour }

    public init(hour: Int, steps: Int) {
        self.hour = min(max(hour, 0), 23)
        self.steps = max(0, steps)
    }
}
