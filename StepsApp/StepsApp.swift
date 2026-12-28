import BackgroundTasks
import SwiftUI
import UserNotifications
import WidgetKit

@main
struct StepsApp: App {
    @State private var viewModel = StepsViewModel()
    @Environment(\.scenePhase) private var scenePhase

    private let notificationDelegate = NotificationForegroundDelegate()

    private static var isRunningUnitTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    init() {
        guard !Self.isRunningUnitTests else { return }
        UNUserNotificationCenter.current().delegate = notificationDelegate
        _ = BGTaskScheduler.shared.register(
            forTaskWithIdentifier: NotificationScheduler.backgroundTaskIdentifier,
            using: nil
        ) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            Self.handleBackgroundRefresh(task: refreshTask)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootTabView(viewModel: viewModel)
                .preferredColorScheme(.dark)
                .tint(ChronoColorScale.goldAccent)
                .task {
                    guard !Self.isRunningUnitTests else { return }
                    await viewModel.onAppear()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    guard !Self.isRunningUnitTests else { return }
                    switch newPhase {
                    case .active:
                        Task { await viewModel.onSceneBecameActive() }
                    case .background:
                        NotificationScheduler.shared.scheduleNextBackgroundRefresh(
                            settings: viewModel.notificationSettings
                        )
                    default:
                        break
                    }
                }
        }
    }

    private static func handleBackgroundRefresh(task: BGAppRefreshTask) {
        let completion = TaskCompletionGuard(task: task)
        let work = Task {
            let store = SharedStepStore.shared
            let scheduler = NotificationScheduler.shared
            let pedometer = PedometerService.shared
            let goals = store.loadGoals()
            let settings = store.loadNotificationSettings()
            let now = Date()
            let todayKey = DateKey.string(from: now)

            do {
                let fetched = try await pedometer.backfillLast7Days(now: now)
                let records = store.upsertRecords(fetched)
                let snapshot = StepMetricsEngine.buildSnapshot(
                    records: records,
                    goals: goals,
                    referenceDate: now
                )
                store.saveSnapshot(snapshot)
                WidgetCenter.shared.reloadAllTimelines()

                let streaks = StreakCalculator.compute(
                    records: records,
                    goals: goals,
                    referenceDate: now
                )
                let evaluation = NotificationEvaluator.evaluate(
                    todaySteps: records[todayKey]?.steps ?? 0,
                    dateKey: todayKey,
                    now: now,
                    goals: goals,
                    streaks: streaks,
                    settings: settings,
                    alreadyNotifiedMilestones: store.notifiedMilestones(on: todayKey)
                )
                await scheduler.apply(
                    evaluation: evaluation,
                    goals: goals,
                    store: store,
                    dateKey: todayKey
                )
                scheduler.scheduleNextBackgroundRefresh(settings: settings, now: Date())
                completion.finish(success: !Task.isCancelled)
            } catch {
                scheduler.scheduleNextBackgroundRefresh(settings: settings, now: Date())
                completion.finish(success: false)
            }
        }

        task.expirationHandler = {
            work.cancel()
            completion.finish(success: false)
        }
    }
}

private final class NotificationForegroundDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}

private final class TaskCompletionGuard: @unchecked Sendable {
    private let lock = NSLock()
    private let task: BGAppRefreshTask
    private var completed = false

    init(task: BGAppRefreshTask) {
        self.task = task
    }

    func finish(success: Bool) {
        lock.lock()
        guard !completed else {
            lock.unlock()
            return
        }
        completed = true
        lock.unlock()
        task.setTaskCompleted(success: success)
    }
}
