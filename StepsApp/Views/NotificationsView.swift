import SwiftUI
import UIKit
import UserNotifications

public struct NotificationsView: View {
    @Bindable var viewModel: StepsViewModel
    @Environment(\.openURL) private var openURL

    @State private var editorTarget: RuleEditorTarget?
    @State private var isSendingTest = false
    @State private var testResult: TestNotificationResult?

    public init(viewModel: StepsViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        NavigationStack {
            List {
                if viewModel.notificationAuthStatus == .notDetermined || viewModel.notificationAuthStatus == .denied {
                    permissionSection
                }

                conditionalRulesSection
                streakDangerSection
                congratsSection
                verificationSection
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(ChronoColorScale.background)
            .navigationTitle("Rappels")
            .navigationBarTitleDisplayMode(.large)
            .toolbarBackground(ChronoColorScale.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        editorTarget = .create
                    } label: {
                        Image(systemName: "plus")
                            .fontWeight(.semibold)
                            .foregroundStyle(ChronoColorScale.goldAccent)
                    }
                    .accessibilityLabel("Ajouter un rappel")
                }
            }
            .sheet(item: $editorTarget) { target in
                RuleEditorSheet(
                    existingRule: target.rule,
                    dailyGoal: viewModel.goals.dailyGoal,
                    onSave: { rule in
                        viewModel.addOrUpdateRule(rule)
                    },
                    onDelete: { id in
                        viewModel.deleteRule(id: id)
                    }
                )
                .preferredColorScheme(.dark)
            }
        }
    }

    private var permissionSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: viewModel.notificationAuthStatus == .denied ? "bell.slash" : "bell.badge")
                        .foregroundStyle(ChronoColorScale.goldAccent)
                        .imageScale(.medium)
                    Text(viewModel.notificationAuthStatus == .denied ? "Notifications bloquées" : "Notifications désactivées")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ChronoColorScale.primaryText)
                }

                Text(
                    viewModel.notificationAuthStatus == .denied
                        ? "Activez les notifications pour Steps dans les réglages iOS."
                        : "Autorisez les alertes pour recevoir vos rappels de pas et les paliers franchis."
                )
                .font(.footnote)
                .foregroundStyle(ChronoColorScale.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

                if viewModel.notificationAuthStatus == .denied {
                    Button("Ouvrir Réglages") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            openURL(url)
                        }
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(ChronoColorScale.goldAccent)
                } else {
                    Button("Autoriser les notifications") {
                        Task {
                            await viewModel.requestNotificationAuthorization()
                        }
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(ChronoColorScale.goldAccent)
                }
            }
            .padding(.vertical, 4)
            .listRowBackground(ChronoColorScale.surface)
        }
    }

    private var conditionalRulesSection: some View {
        Section {
            if viewModel.notificationSettings.customRules.isEmpty {
                Text("Aucun rappel configuré. Touchez + pour ajouter une règle.")
                    .font(.footnote)
                    .foregroundStyle(ChronoColorScale.secondaryText)
                    .listRowBackground(ChronoColorScale.surface)
            } else {
                ForEach(viewModel.notificationSettings.customRules) { rule in
                    HStack(spacing: 12) {
                        Button {
                            editorTarget = .edit(rule)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(rule.title)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(
                                        rule.isEnabled
                                            ? ChronoColorScale.primaryText
                                            : ChronoColorScale.secondaryText
                                    )
                                    .lineLimit(1)

                                HStack(spacing: 10) {
                                    Text(formatTime(hour: rule.hour, minute: rule.minute))
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(ChronoColorScale.goldAccent)
                                    Text(thresholdSummary(for: rule))
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(ChronoColorScale.secondaryText)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        Toggle(
                            "",
                            isOn: Binding(
                                get: { rule.isEnabled },
                                set: { viewModel.toggleRule(id: rule.id, isEnabled: $0) }
                            )
                        )
                        .labelsHidden()
                        .tint(ChronoColorScale.goldAccent)
                        .accessibilityLabel(rule.title)
                    }
                    .listRowBackground(ChronoColorScale.surface)
                    .listRowSeparatorTint(ChronoColorScale.hairline)
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            viewModel.deleteRule(id: rule.id)
                        } label: {
                            Label("Supprimer", systemImage: "trash")
                        }
                    }
                }
            }
        } header: {
            Text("Rappels conditionnels")
                .foregroundStyle(ChronoColorScale.secondaryText)
                .textCase(nil)
        } footer: {
            Text("Chaque rappel est annulé automatiquement si le seuil est atteint avant l'heure prévue.")
                .foregroundStyle(ChronoColorScale.tertiaryText)
        }
    }

    private var streakDangerSection: some View {
        Section {
            Toggle("Alerte série en danger", isOn: streakDangerEnabledBinding)
                .foregroundStyle(ChronoColorScale.primaryText)
                .tint(ChronoColorScale.goldAccent)
                .listRowBackground(ChronoColorScale.surface)
                .listRowSeparatorTint(ChronoColorScale.hairline)

            DatePicker(
                "Heure d'alerte",
                selection: streakDangerTimeBinding,
                displayedComponents: .hourAndMinute
            )
            .environment(\.locale, Locale(identifier: "fr_FR"))
            .foregroundStyle(
                viewModel.notificationSettings.streakDangerEnabled
                    ? ChronoColorScale.primaryText
                    : ChronoColorScale.tertiaryText
            )
            .disabled(!viewModel.notificationSettings.streakDangerEnabled)
            .listRowBackground(ChronoColorScale.surface)
        } header: {
            Text("Série en danger")
                .foregroundStyle(ChronoColorScale.secondaryText)
                .textCase(nil)
        } footer: {
            Text("Envoie une alerte si votre série est active et que l'objectif quotidien n'est pas encore atteint.")
                .foregroundStyle(ChronoColorScale.tertiaryText)
        }
    }

    private var congratsSection: some View {
        Section {
            Toggle(isOn: dailyGoalCongratsBinding) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Objectif principal")
                        .foregroundStyle(ChronoColorScale.primaryText)
                    Text("\(ChronoColorScale.formatSteps(viewModel.goals.dailyGoal)) pas")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(ChronoColorScale.secondaryText)
                }
            }
            .tint(ChronoColorScale.progressColor(for: 1.0))
            .listRowBackground(ChronoColorScale.surface)
            .listRowSeparatorTint(ChronoColorScale.hairline)

            Toggle(isOn: goldGoalCongratsBinding) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Jour doré")
                        .foregroundStyle(ChronoColorScale.primaryText)
                    Text("\(ChronoColorScale.formatSteps(viewModel.goals.goldGoal)) pas")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(ChronoColorScale.secondaryText)
                }
            }
            .tint(ChronoColorScale.goldAccent)
            .listRowBackground(ChronoColorScale.surface)
        } header: {
            Text("Félicitations")
                .foregroundStyle(ChronoColorScale.secondaryText)
                .textCase(nil)
        }
    }

    private var verificationSection: some View {
        Section {
            Button {
                guard !isSendingTest else { return }
                isSendingTest = true
                testResult = nil
                Task {
                    await viewModel.sendTestNotification()
                    isSendingTest = false
                    if viewModel.notificationAuthStatus == .authorized
                        || viewModel.notificationAuthStatus == .provisional {
                        testResult = .sent
                    } else {
                        testResult = .denied
                    }
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "paperplane")
                        .foregroundStyle(ChronoColorScale.goldAccent)
                    Text("Envoyer une notification test")
                        .foregroundStyle(ChronoColorScale.primaryText)
                    Spacer()
                    if isSendingTest {
                        ProgressView()
                            .tint(ChronoColorScale.goldAccent)
                    }
                }
            }
            .disabled(isSendingTest)
            .listRowBackground(ChronoColorScale.surface)
            .listRowSeparatorTint(ChronoColorScale.hairline)

            if let testResult {
                HStack(spacing: 8) {
                    Image(systemName: testResult == .sent ? "checkmark.circle" : "exclamationmark.triangle")
                        .foregroundStyle(
                            testResult == .sent
                                ? ChronoColorScale.progressColor(for: 1.0)
                                : ChronoColorScale.progressColor(for: 0.0)
                        )
                    Text(
                        testResult == .sent
                            ? "Notification envoyée (affichage dans 1 s)."
                            : "Notifications refusées. Activez-les dans Réglages."
                    )
                    .font(.footnote)
                    .foregroundStyle(ChronoColorScale.secondaryText)
                }
                .listRowBackground(ChronoColorScale.surface)
            }
        } header: {
            Text("Vérification")
                .foregroundStyle(ChronoColorScale.secondaryText)
                .textCase(nil)
        } footer: {
            Text("Sans accès Santé, iOS actualise les rappels selon vos ouvertures de l'app et les rafraîchissements en arrière-plan.")
                .foregroundStyle(ChronoColorScale.tertiaryText)
        }
    }

    private var streakDangerEnabledBinding: Binding<Bool> {
        Binding(
            get: { viewModel.notificationSettings.streakDangerEnabled },
            set: { newValue in
                var updated = viewModel.notificationSettings
                updated.streakDangerEnabled = newValue
                viewModel.updateNotificationSettings(updated)
            }
        )
    }

    private var streakDangerTimeBinding: Binding<Date> {
        Binding(
            get: {
                Self.dateFrom(
                    hour: viewModel.notificationSettings.streakDangerHour,
                    minute: viewModel.notificationSettings.streakDangerMinute
                )
            },
            set: { newDate in
                let parts = DateKey.isoCalendar.dateComponents([.hour, .minute], from: newDate)
                var updated = viewModel.notificationSettings
                updated.streakDangerHour = parts.hour ?? 20
                updated.streakDangerMinute = parts.minute ?? 30
                viewModel.updateNotificationSettings(updated)
            }
        )
    }

    private var dailyGoalCongratsBinding: Binding<Bool> {
        Binding(
            get: { viewModel.notificationSettings.dailyGoalCongratsEnabled },
            set: { newValue in
                var updated = viewModel.notificationSettings
                updated.dailyGoalCongratsEnabled = newValue
                viewModel.updateNotificationSettings(updated)
            }
        )
    }

    private var goldGoalCongratsBinding: Binding<Bool> {
        Binding(
            get: { viewModel.notificationSettings.goldGoalCongratsEnabled },
            set: { newValue in
                var updated = viewModel.notificationSettings
                updated.goldGoalCongratsEnabled = newValue
                viewModel.updateNotificationSettings(updated)
            }
        )
    }

    private func thresholdSummary(for rule: ConditionalReminderRule) -> String {
        let required = rule.requiredSteps(for: viewModel.goals.dailyGoal)
        switch rule.thresholdKind {
        case .percentage:
            return "< \(rule.thresholdValue) % (\(ChronoColorScale.formatSteps(required)) pas)"
        case .absoluteSteps:
            return "< \(ChronoColorScale.formatSteps(required)) pas"
        }
    }

    private func formatTime(hour: Int, minute: Int) -> String {
        String(format: "%02d:%02d", min(max(hour, 0), 23), min(max(minute, 0), 59))
    }

    fileprivate static func dateFrom(hour: Int, minute: Int) -> Date {
        let calendar = DateKey.isoCalendar
        var components = calendar.dateComponents([.year, .month, .day], from: Date())
        components.hour = min(max(hour, 0), 23)
        components.minute = min(max(minute, 0), 59)
        components.second = 0
        return calendar.date(from: components) ?? Date()
    }
}

private enum RuleEditorTarget: Identifiable {
    case create
    case edit(ConditionalReminderRule)

    var id: String {
        switch self {
        case .create:
            return "create"
        case .edit(let rule):
            return rule.id.uuidString
        }
    }

    var rule: ConditionalReminderRule? {
        switch self {
        case .create:
            return nil
        case .edit(let rule):
            return rule
        }
    }
}

private enum TestNotificationResult {
    case sent
    case denied
}

private struct RuleEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    let existingRule: ConditionalReminderRule?
    let dailyGoal: Int
    let onSave: (ConditionalReminderRule) -> Void
    let onDelete: (UUID) -> Void

    @State private var title: String
    @State private var time: Date
    @State private var thresholdKind: ThresholdKind
    @State private var percentageValue: Int
    @State private var absoluteStepsValue: Int

    init(
        existingRule: ConditionalReminderRule?,
        dailyGoal: Int,
        onSave: @escaping (ConditionalReminderRule) -> Void,
        onDelete: @escaping (UUID) -> Void
    ) {
        self.existingRule = existingRule
        self.dailyGoal = max(1, dailyGoal)
        self.onSave = onSave
        self.onDelete = onDelete

        let rule = existingRule
        _title = State(initialValue: rule?.title ?? "")
        _time = State(initialValue: NotificationsView.dateFrom(hour: rule?.hour ?? 16, minute: rule?.minute ?? 0))
        _thresholdKind = State(initialValue: rule?.thresholdKind ?? .percentage)
        if rule?.thresholdKind == .absoluteSteps {
            _percentageValue = State(initialValue: 50)
            _absoluteStepsValue = State(initialValue: max(500, rule?.thresholdValue ?? 5_000))
        } else {
            _percentageValue = State(initialValue: min(max(rule?.thresholdValue ?? 50, 5), 200))
            _absoluteStepsValue = State(initialValue: max(500, (max(1, dailyGoal) / 2 / 500) * 500))
        }
    }

    private var previewRequiredSteps: Int {
        let candidate = ConditionalReminderRule(
            title: title,
            hour: 0,
            minute: 0,
            thresholdKind: thresholdKind,
            thresholdValue: thresholdKind == .percentage ? percentageValue : absoluteStepsValue
        )
        return candidate.requiredSteps(for: dailyGoal)
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Objectif mi-parcours", text: $title)
                        .foregroundStyle(ChronoColorScale.primaryText)
                        .listRowBackground(ChronoColorScale.surface)
                        .listRowSeparatorTint(ChronoColorScale.hairline)

                    DatePicker("Heure", selection: $time, displayedComponents: .hourAndMinute)
                        .environment(\.locale, Locale(identifier: "fr_FR"))
                        .foregroundStyle(ChronoColorScale.primaryText)
                        .listRowBackground(ChronoColorScale.surface)
                } header: {
                    Text("Rappel")
                        .foregroundStyle(ChronoColorScale.secondaryText)
                        .textCase(nil)
                }

                Section {
                    Picker("Type de seuil", selection: $thresholdKind) {
                        Text("Pourcentage").tag(ThresholdKind.percentage)
                        Text("Pas").tag(ThresholdKind.absoluteSteps)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(ChronoColorScale.surface)
                    .listRowSeparatorTint(ChronoColorScale.hairline)

                    if thresholdKind == .percentage {
                        VStack(alignment: .leading, spacing: 8) {
                            Stepper(value: $percentageValue, in: 5...200, step: 5) {
                                HStack {
                                    Text("Seuil")
                                        .foregroundStyle(ChronoColorScale.primaryText)
                                    Spacer()
                                    Text("\(percentageValue) %")
                                        .font(.body.monospacedDigit())
                                        .foregroundStyle(ChronoColorScale.goldAccent)
                                }
                            }
                            Slider(
                                value: Binding(
                                    get: { Double(percentageValue) },
                                    set: { percentageValue = Int($0.rounded()) }
                                ),
                                in: 5...200,
                                step: 5
                            )
                            .tint(ChronoColorScale.goldAccent)
                        }
                        .listRowBackground(ChronoColorScale.surface)
                        .listRowSeparatorTint(ChronoColorScale.hairline)
                    } else {
                        Stepper(value: $absoluteStepsValue, in: 500...40_000, step: 500) {
                            HStack {
                                Text("Seuil")
                                    .foregroundStyle(ChronoColorScale.primaryText)
                                Spacer()
                                Text("\(ChronoColorScale.formatSteps(absoluteStepsValue)) pas")
                                    .font(.body.monospacedDigit())
                                    .foregroundStyle(ChronoColorScale.goldAccent)
                            }
                        }
                        .listRowBackground(ChronoColorScale.surface)
                        .listRowSeparatorTint(ChronoColorScale.hairline)
                    }

                    HStack {
                        Text("Déclenchement sous")
                            .foregroundStyle(ChronoColorScale.secondaryText)
                        Spacer()
                        Text("\(ChronoColorScale.formatSteps(previewRequiredSteps)) pas")
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundStyle(ChronoColorScale.primaryText)
                    }
                    .listRowBackground(ChronoColorScale.surface)
                } header: {
                    Text("Condition")
                        .foregroundStyle(ChronoColorScale.secondaryText)
                        .textCase(nil)
                }

                if let existingRule {
                    Section {
                        Button(role: .destructive) {
                            onDelete(existingRule.id)
                            dismiss()
                        } label: {
                            HStack {
                                Spacer()
                                Text("Supprimer ce rappel")
                                Spacer()
                            }
                        }
                        .listRowBackground(ChronoColorScale.surface)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(ChronoColorScale.background)
            .navigationTitle(existingRule == nil ? "Nouveau rappel" : "Modifier le rappel")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(ChronoColorScale.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") {
                        dismiss()
                    }
                    .foregroundStyle(ChronoColorScale.secondaryText)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        save()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(canSave ? ChronoColorScale.goldAccent : ChronoColorScale.tertiaryText)
                    .disabled(!canSave)
                }
            }
        }
    }

    private func save() {
        let components = DateKey.isoCalendar.dateComponents([.hour, .minute], from: time)
        let rule = ConditionalReminderRule(
            id: existingRule?.id ?? UUID(),
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            hour: components.hour ?? 16,
            minute: components.minute ?? 0,
            thresholdKind: thresholdKind,
            thresholdValue: thresholdKind == .percentage ? percentageValue : absoluteStepsValue,
            isEnabled: existingRule?.isEnabled ?? true
        )
        onSave(rule)
        dismiss()
    }
}
