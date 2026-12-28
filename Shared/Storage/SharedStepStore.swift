import Foundation

public final class SharedStepStore: @unchecked Sendable {
    public static let shared = SharedStepStore()
    public static let defaultAppGroupID = "group.com.squenger.steps"

    private enum Keys {
        static let records = "steps.records.v1"
        static let goals = "steps.goals.v1"
        static let notificationSettings = "steps.notificationSettings.v1"
        static let snapshot = "steps.widgetSnapshot.v1"
        static let milestones = "steps.notifiedMilestones.v1"
    }

    public let activeAppGroupID: String?

    private let defaults: UserDefaults
    private let lock = NSLock()
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public static func resolvedAppGroupID(bundle: Bundle = .main) -> String? {
        if let altGroups = bundle.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] {
            for groupID in altGroups {
                let trimmed = groupID.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty, UserDefaults(suiteName: trimmed) != nil {
                    return trimmed
                }
            }
        }
        if UserDefaults(suiteName: defaultAppGroupID) != nil,
           FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: defaultAppGroupID) != nil {
            return defaultAppGroupID
        }
        return nil
    }

    public init(userDefaults: UserDefaults? = nil, activeAppGroupID: String? = nil) {
        if let userDefaults {
            self.defaults = userDefaults
            self.activeAppGroupID = activeAppGroupID
        } else {
            let resolvedID = activeAppGroupID ?? Self.resolvedAppGroupID()
            if let resolvedID, let suite = UserDefaults(suiteName: resolvedID) {
                self.defaults = suite
                self.activeAppGroupID = resolvedID
            } else {
                self.defaults = .standard
                self.activeAppGroupID = nil
            }
        }
    }

    public func loadRecords() -> [String: StepDayRecord] {
        lock.lock()
        defer { lock.unlock() }
        return loadValueUnlocked([String: StepDayRecord].self, forKey: Keys.records) ?? [:]
    }

    public func saveRecords(_ records: [String: StepDayRecord]) {
        lock.lock()
        defer { lock.unlock() }
        saveValueUnlocked(records, forKey: Keys.records)
    }

    @discardableResult
    public func upsertRecords(_ incoming: [StepDayRecord]) -> [String: StepDayRecord] {
        lock.lock()
        defer { lock.unlock() }
        var records = loadValueUnlocked([String: StepDayRecord].self, forKey: Keys.records) ?? [:]
        for record in incoming {
            if let existing = records[record.dateKey] {
                records[record.dateKey] = StepDayRecord(
                    dateKey: record.dateKey,
                    steps: record.steps,
                    distanceMeters: record.distanceMeters > 0 ? record.distanceMeters : existing.distanceMeters,
                    floorsAscended: record.floorsAscended > 0 ? record.floorsAscended : existing.floorsAscended,
                    usedJoker: existing.usedJoker || record.usedJoker,
                    lastUpdated: max(existing.lastUpdated, record.lastUpdated)
                )
            } else {
                records[record.dateKey] = record
            }
        }
        saveValueUnlocked(records, forKey: Keys.records)
        return records
    }

    @discardableResult
    public func setJoker(for dateKey: String, enabled: Bool) -> [String: StepDayRecord] {
        lock.lock()
        defer { lock.unlock() }
        var records = loadValueUnlocked([String: StepDayRecord].self, forKey: Keys.records) ?? [:]
        if var existing = records[dateKey] {
            existing.usedJoker = enabled
            existing.lastUpdated = Date()
            records[dateKey] = existing
        } else {
            records[dateKey] = StepDayRecord(
                dateKey: dateKey,
                steps: 0,
                usedJoker: enabled
            )
        }
        saveValueUnlocked(records, forKey: Keys.records)
        return records
    }

    public func loadGoals() -> UserGoals {
        lock.lock()
        defer { lock.unlock() }
        return loadValueUnlocked(UserGoals.self, forKey: Keys.goals) ?? .defaultGoals
    }

    public func saveGoals(_ goals: UserGoals) {
        lock.lock()
        defer { lock.unlock() }
        saveValueUnlocked(goals, forKey: Keys.goals)
    }

    public func loadNotificationSettings() -> NotificationSettings {
        lock.lock()
        defer { lock.unlock() }
        return loadValueUnlocked(NotificationSettings.self, forKey: Keys.notificationSettings) ?? .defaultSettings
    }

    public func saveNotificationSettings(_ settings: NotificationSettings) {
        lock.lock()
        defer { lock.unlock() }
        saveValueUnlocked(settings, forKey: Keys.notificationSettings)
    }

    public func loadSnapshot() -> WidgetSnapshot? {
        lock.lock()
        defer { lock.unlock() }
        return loadValueUnlocked(WidgetSnapshot.self, forKey: Keys.snapshot)
    }

    public func saveSnapshot(_ snapshot: WidgetSnapshot) {
        lock.lock()
        defer { lock.unlock() }
        saveValueUnlocked(snapshot, forKey: Keys.snapshot)
    }

    public func notifiedMilestones(on dateKey: String) -> Set<String> {
        lock.lock()
        defer { lock.unlock() }
        let store = loadValueUnlocked([String: [String]].self, forKey: Keys.milestones) ?? [:]
        return Set(store[dateKey] ?? [])
    }

    public func hasNotifiedMilestone(_ milestoneKey: String, on dateKey: String) -> Bool {
        notifiedMilestones(on: dateKey).contains(milestoneKey)
    }

    public func markMilestoneNotified(_ milestoneKey: String, on dateKey: String) {
        lock.lock()
        defer { lock.unlock() }
        var store = loadValueUnlocked([String: [String]].self, forKey: Keys.milestones) ?? [:]
        var daySet = Set(store[dateKey] ?? [])
        daySet.insert(milestoneKey)
        store[dateKey] = daySet.sorted()

        let cutoffKey = DateKey.addingDays(-30, to: dateKey)
        if cutoffKey != dateKey {
            store = store.filter { $0.key >= cutoffKey }
        }
        saveValueUnlocked(store, forKey: Keys.milestones)
    }

    private func loadValueUnlocked<T: Decodable>(_ type: T.Type, forKey key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? decoder.decode(type, from: data)
    }

    private func saveValueUnlocked<T: Encodable>(_ value: T, forKey key: String) {
        // Avoid overwriting persisted state if encoding ever fails.
        guard let data = try? encoder.encode(value) else { return }
        defaults.set(data, forKey: key)
    }
}
