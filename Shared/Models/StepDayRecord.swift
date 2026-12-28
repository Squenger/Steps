import Foundation

public struct StepDayRecord: Codable, Equatable, Identifiable, Sendable {
    public let dateKey: String
    public var steps: Int
    public var distanceMeters: Double
    public var floorsAscended: Int
    public var usedJoker: Bool
    public var lastUpdated: Date
    public var id: String { dateKey }

    public init(
        dateKey: String,
        steps: Int,
        distanceMeters: Double = 0,
        floorsAscended: Int = 0,
        usedJoker: Bool = false,
        lastUpdated: Date = Date()
    ) {
        self.dateKey = dateKey
        self.steps = steps
        self.distanceMeters = distanceMeters
        self.floorsAscended = floorsAscended
        self.usedJoker = usedJoker
        self.lastUpdated = lastUpdated
    }
}
