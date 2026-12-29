import Foundation
import WidgetKit

public struct StepsTimelineEntry: TimelineEntry {
    public let date: Date
    public let snapshot: WidgetSnapshot

    public init(date: Date, snapshot: WidgetSnapshot) {
        self.date = date
        self.snapshot = snapshot
    }
}

public struct StepsTimelineProvider: TimelineProvider {
    public init() {}

    public func placeholder(in context: Context) -> StepsTimelineEntry {
        StepsTimelineEntry(date: Date(), snapshot: .placeholder)
    }

    public func getSnapshot(in context: Context, completion: @escaping (StepsTimelineEntry) -> Void) {
        if context.isPreview {
            let snapshot = SharedStepStore.shared.loadSnapshot() ?? .placeholder
            completion(StepsTimelineEntry(date: Date(), snapshot: snapshot))
            return
        }

        Task {
            let entry = await Self.loadLiveEntry(fallbackToPlaceholder: true)
            completion(entry)
        }
    }

    public func getTimeline(in context: Context, completion: @escaping (Timeline<StepsTimelineEntry>) -> Void) {
        Task {
            let now = Date()
            let entry = await Self.loadLiveEntry(now: now, fallbackToPlaceholder: false)
            let nextRefresh = Calendar.current.date(byAdding: .minute, value: 15, to: now)
                ?? now.addingTimeInterval(900)
            completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
        }
    }

    private static func loadLiveEntry(
        now: Date = Date(),
        fallbackToPlaceholder: Bool
    ) async -> StepsTimelineEntry {
        let store = SharedStepStore.shared
        let calendar = DateKey.isoCalendar
        let goals = store.loadGoals()
        var records = store.loadRecords()

        do {
            // Backfill the trailing 7 days so the Large Weekly Widget stays fresh even if the app was not opened.
            let fetched = try await PedometerService.shared.backfillLast7Days(now: now, calendar: calendar)
            records = store.upsertRecords(fetched)
        } catch {
            do {
                // Query yesterday alongside today so midnight rollover preserves late-night steps.
                let todayKey = DateKey.string(from: now, calendar: calendar)
                let yesterdayKey = DateKey.addingDays(-1, to: todayKey, calendar: calendar)
                let todayRecord = try await PedometerService.shared.queryToday(now: now, calendar: calendar)
                var incoming = [todayRecord]
                if let yesterdayRecord = try? await PedometerService.shared.queryDay(for: yesterdayKey, now: now, calendar: calendar),
                   yesterdayRecord.steps > 0 || records[yesterdayKey] != nil {
                    incoming.append(yesterdayRecord)
                }
                records = store.upsertRecords(incoming)
            } catch {
                // Fall back to stored records when CoreMotion is unavailable or unauthorized.
            }
        }

        if records.isEmpty, let existingSnapshot = store.loadSnapshot() {
            return StepsTimelineEntry(date: now, snapshot: existingSnapshot)
        }
        if records.isEmpty, fallbackToPlaceholder {
            return StepsTimelineEntry(date: now, snapshot: .placeholder)
        }

        let snapshot = StepMetricsEngine.buildSnapshot(
            records: records,
            goals: goals,
            referenceDate: now,
            calendar: calendar
        )
        store.saveSnapshot(snapshot)
        return StepsTimelineEntry(date: now, snapshot: snapshot)
    }
}
