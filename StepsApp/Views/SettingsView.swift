import CoreMotion
import SwiftUI

public struct SettingsView: View {
    @Bindable var viewModel: StepsViewModel

    @State private var draftDailyGoal: Int = 10_000
    @State private var draftGoldGoal: Int = 15_000
    @State private var draftWeeklyAverageGoal: Int = 10_000
    @State private var showSavedConfirmation = false
    @State private var goldWasAdjusted = false

    #if targetEnvironment(simulator)
    private static let simulatorPresets = [1_800, 5_400, 9_600, 12_600, 15_450]
    #endif

    public init(viewModel: StepsViewModel) {
        self.viewModel = viewModel
    }

    private var hasUnsavedGoals: Bool {
        draftDailyGoal != viewModel.goals.dailyGoal
            || draftGoldGoal != viewModel.goals.goldGoal
            || draftWeeklyAverageGoal != viewModel.goals.weeklyAverageGoal
    }

    public var body: some View {
        NavigationStack {
            Form {
                goalsSection
                jokerSection
                syncSection

                #if targetEnvironment(simulator)
                simulatorSection
                #endif

                aboutSection
            }
            .scrollContentBackground(.hidden)
            .background(ChronoColorScale.background)
            .navigationTitle("Réglages")
            .navigationBarTitleDisplayMode(.large)
            .toolbarBackground(ChronoColorScale.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .onAppear(perform: syncDraftFromGoals)
            .onChange(of: viewModel.goals) { _, _ in
                syncDraftFromGoals()
            }
        }
    }

    private var goalsSection: some View {
        Section {
            Stepper(value: dailyGoalBinding, in: 1_000...50_000, step: 500) {
                HStack {
                    Text("Objectif quotidien")
                        .foregroundStyle(ChronoColorScale.primaryText)
                    Spacer()
                    Text(ChronoColorScale.formatSteps(draftDailyGoal))
                        .font(.body.monospacedDigit())
                        .foregroundStyle(ChronoColorScale.progressColor(for: 1.0))
                }
            }
            .listRowBackground(ChronoColorScale.surface)
            .listRowSeparatorTint(ChronoColorScale.hairline)

            Stepper(value: goldGoalBinding, in: (draftDailyGoal + 500)...60_000, step: 500) {
                HStack {
                    Text("Objectif Gold")
                        .foregroundStyle(ChronoColorScale.primaryText)
                    Spacer()
                    Text(ChronoColorScale.formatSteps(draftGoldGoal))
                        .font(.body.monospacedDigit())
                        .foregroundStyle(ChronoColorScale.goldAccent)
                }
            }
            .listRowBackground(ChronoColorScale.surface)
            .listRowSeparatorTint(ChronoColorScale.hairline)

            Stepper(value: $draftWeeklyAverageGoal, in: 1_000...50_000, step: 500) {
                HStack {
                    Text("Objectif moyenne hebdo")
                        .foregroundStyle(ChronoColorScale.primaryText)
                    Spacer()
                    Text(ChronoColorScale.formatSteps(draftWeeklyAverageGoal))
                        .font(.body.monospacedDigit())
                        .foregroundStyle(ChronoColorScale.primaryText)
                }
            }
            .onChange(of: draftWeeklyAverageGoal) { _, _ in
                showSavedConfirmation = false
            }
            .listRowBackground(ChronoColorScale.surface)
            .listRowSeparatorTint(ChronoColorScale.hairline)

            Button {
                let updated = UserGoals(
                    dailyGoal: draftDailyGoal,
                    goldGoal: max(draftDailyGoal + 500, draftGoldGoal),
                    weeklyAverageGoal: draftWeeklyAverageGoal,
                    weeklyJokerLimit: viewModel.goals.weeklyJokerLimit
                )
                viewModel.updateGoals(updated)
                goldWasAdjusted = false
                showSavedConfirmation = true
            } label: {
                HStack {
                    Text("Enregistrer")
                        .fontWeight(.semibold)
                        .foregroundStyle(
                            hasUnsavedGoals
                                ? ChronoColorScale.goldAccent
                                : ChronoColorScale.tertiaryText
                        )
                    Spacer()
                    if showSavedConfirmation && !hasUnsavedGoals {
                        Label("Enregistré", systemImage: "checkmark")
                            .font(.caption)
                            .foregroundStyle(ChronoColorScale.progressColor(for: 1.0))
                    }
                }
            }
            .disabled(!hasUnsavedGoals)
            .listRowBackground(ChronoColorScale.surface)
        } header: {
            Text("Objectifs")
                .foregroundStyle(ChronoColorScale.secondaryText)
                .textCase(nil)
        } footer: {
            if goldWasAdjusted {
                Text("L'objectif Gold reste au moins 500 pas au-dessus de l'objectif quotidien.")
                    .foregroundStyle(ChronoColorScale.goldAccent)
            }
        }
    }

    private var jokerSection: some View {
        Section {
            HStack {
                Label("Quota hebdomadaire", systemImage: "shield")
                    .foregroundStyle(ChronoColorScale.primaryText)
                Spacer()
                Text("\(viewModel.goals.weeklyJokerLimit) \(viewModel.goals.weeklyJokerLimit > 1 ? "jokers" : "joker") / semaine")
                    .font(.body.monospacedDigit())
                    .foregroundStyle(ChronoColorScale.secondaryText)
            }
            .listRowBackground(ChronoColorScale.surface)
            .listRowSeparatorTint(ChronoColorScale.hairline)

            HStack {
                Text("Restant cette semaine")
                    .foregroundStyle(ChronoColorScale.primaryText)
                Spacer()
                Text("\(viewModel.streaks.jokersRemainingThisWeek)")
                    .font(.body.weight(.semibold).monospacedDigit())
                    .foregroundStyle(
                        viewModel.streaks.jokersRemainingThisWeek > 0
                            ? ChronoColorScale.goldAccent
                            : ChronoColorScale.secondaryText
                    )
            }
            .listRowBackground(ChronoColorScale.surface)
        } header: {
            Text("Jour joker")
                .foregroundStyle(ChronoColorScale.secondaryText)
                .textCase(nil)
        } footer: {
            Text("Le joker protège votre série quotidienne une fois par semaine (lundi à dimanche) sans modifier la moyenne hebdomadaire réelle.")
                .foregroundStyle(ChronoColorScale.tertiaryText)
        }
    }

    private var syncSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 4) {
                Text("Stockage partagé")
                    .foregroundStyle(ChronoColorScale.primaryText)
                Text(viewModel.activeAppGroupID ?? "Stockage local (fallback)")
                    .font(.caption.monospaced())
                    .foregroundStyle(
                        viewModel.activeAppGroupID != nil
                            ? ChronoColorScale.secondaryText
                            : ChronoColorScale.goldAccent
                    )
            }
            .listRowBackground(ChronoColorScale.surface)
            .listRowSeparatorTint(ChronoColorScale.hairline)

            HStack {
                Text("Capteur de mouvement")
                    .foregroundStyle(ChronoColorScale.primaryText)
                Spacer()
                Text(motionStatusLabel)
                    .font(.subheadline)
                    .foregroundStyle(motionStatusColor)
            }
            .listRowBackground(ChronoColorScale.surface)
            .listRowSeparatorTint(ChronoColorScale.hairline)

            HStack {
                Text("Dernière synchronisation")
                    .foregroundStyle(ChronoColorScale.primaryText)
                Spacer()
                Text(lastSyncedLabel)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(ChronoColorScale.secondaryText)
            }
            .listRowBackground(ChronoColorScale.surface)
            .listRowSeparatorTint(ChronoColorScale.hairline)

            Button {
                Task {
                    await viewModel.refreshNow()
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "arrow.clockwise")
                        .foregroundStyle(ChronoColorScale.goldAccent)
                    Text("Synchroniser maintenant")
                        .foregroundStyle(ChronoColorScale.primaryText)
                    Spacer()
                    if viewModel.isRefreshing {
                        ProgressView()
                            .tint(ChronoColorScale.goldAccent)
                    }
                }
            }
            .disabled(viewModel.isRefreshing)
            .listRowBackground(ChronoColorScale.surface)
        } header: {
            Text("Synchronisation")
                .foregroundStyle(ChronoColorScale.secondaryText)
                .textCase(nil)
        }
    }

    #if targetEnvironment(simulator)
    private var simulatorSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Pas simulés aujourd'hui")
                        .foregroundStyle(ChronoColorScale.primaryText)
                    Spacer()
                    Text(ChronoColorScale.formatSteps(viewModel.simulatedTodaySteps))
                        .font(.body.weight(.semibold).monospacedDigit())
                        .foregroundStyle(ChronoColorScale.goldAccent)
                }

                Slider(
                    value: Binding(
                        get: { Double(viewModel.simulatedTodaySteps) },
                        set: { viewModel.applySimulatedSteps(Int($0.rounded())) }
                    ),
                    in: 0...20_000,
                    step: 50
                )
                .tint(ChronoColorScale.goldAccent)

                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3),
                    spacing: 8
                ) {
                    ForEach(Self.simulatorPresets, id: \.self) { preset in
                        let isSelected = viewModel.simulatedTodaySteps == preset
                        Button {
                            viewModel.applySimulatedSteps(preset)
                        } label: {
                            Text(ChronoColorScale.formatSteps(preset))
                                .font(.caption.weight(.medium).monospacedDigit())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .foregroundStyle(
                                    isSelected
                                        ? ChronoColorScale.background
                                        : ChronoColorScale.primaryText
                                )
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(
                                            isSelected
                                                ? ChronoColorScale.goldAccent
                                                : ChronoColorScale.surfaceElevated
                                        )
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(ChronoColorScale.hairline, lineWidth: isSelected ? 0 : 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.vertical, 4)
            .listRowBackground(ChronoColorScale.surface)
        } header: {
            Text("Simulateur (Mac / Xcode)")
                .foregroundStyle(ChronoColorScale.secondaryText)
                .textCase(nil)
        }
    }
    #endif

    private var aboutSection: some View {
        Section {
            HStack {
                Text("Version")
                    .foregroundStyle(ChronoColorScale.primaryText)
                Spacer()
                Text(appVersion)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(ChronoColorScale.secondaryText)
            }
            .listRowBackground(ChronoColorScale.surface)
            .listRowSeparatorTint(ChronoColorScale.hairline)

            Text("Capteur CoreMotion • 100 % local • Zéro suivi")
                .font(.footnote)
                .foregroundStyle(ChronoColorScale.secondaryText)
                .listRowBackground(ChronoColorScale.surface)
        } header: {
            Text("À propos")
                .foregroundStyle(ChronoColorScale.secondaryText)
                .textCase(nil)
        }
    }

    private var dailyGoalBinding: Binding<Int> {
        Binding(
            get: { draftDailyGoal },
            set: { newValue in
                let clamped = max(1_000, newValue)
                draftDailyGoal = clamped
                if draftGoldGoal < clamped + 500 {
                    draftGoldGoal = clamped + 500
                    goldWasAdjusted = true
                } else {
                    goldWasAdjusted = false
                }
                showSavedConfirmation = false
            }
        )
    }

    private var goldGoalBinding: Binding<Int> {
        Binding(
            get: { draftGoldGoal },
            set: { newValue in
                let minimum = draftDailyGoal + 500
                draftGoldGoal = max(minimum, newValue)
                goldWasAdjusted = newValue < minimum
                showSavedConfirmation = false
            }
        )
    }

    private var motionStatusLabel: String {
        guard viewModel.isStepCountingAvailable else {
            return "Indisponible"
        }
        switch viewModel.authorizationStatus {
        case .authorized:
            return "Autorisé"
        case .denied:
            return "Refusé"
        case .restricted:
            return "Restreint"
        case .notDetermined:
            return "En attente"
        @unknown default:
            return "Inconnu"
        }
    }

    private var motionStatusColor: Color {
        guard viewModel.isStepCountingAvailable else {
            return ChronoColorScale.progressColor(for: 0.0)
        }
        switch viewModel.authorizationStatus {
        case .authorized:
            return ChronoColorScale.progressColor(for: 1.0)
        case .denied, .restricted:
            return ChronoColorScale.progressColor(for: 0.0)
        case .notDetermined:
            return ChronoColorScale.secondaryText
        @unknown default:
            return ChronoColorScale.secondaryText
        }
    }

    private var lastSyncedLabel: String {
        guard let date = viewModel.lastSyncedAt else {
            return "Jamais"
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "fr_FR")
        formatter.timeZone = Calendar.current.timeZone
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
    }

    private func syncDraftFromGoals() {
        draftDailyGoal = viewModel.goals.dailyGoal
        draftGoldGoal = max(viewModel.goals.dailyGoal + 500, viewModel.goals.goldGoal)
        draftWeeklyAverageGoal = viewModel.goals.weeklyAverageGoal
        goldWasAdjusted = false
    }
}
