import SwiftUI

public struct ChronoDialView: View {
    public let steps: Int
    public let dailyGoal: Int
    public let goldGoal: Int
    public var showCenterLabels: Bool
    public var compact: Bool
    public var showPercentageInCenter: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        steps: Int,
        dailyGoal: Int,
        goldGoal: Int,
        showCenterLabels: Bool = true,
        compact: Bool = false,
        showPercentageInCenter: Bool = true
    ) {
        self.steps = steps
        self.dailyGoal = dailyGoal
        self.goldGoal = goldGoal
        self.showCenterLabels = showCenterLabels
        self.compact = compact
        self.showPercentageInCenter = showPercentageInCenter
    }

    private var safeSteps: Int {
        max(0, steps)
    }

    private var progress: DailyProgress {
        StepMetricsEngine.dailyProgress(
            steps: safeSteps,
            goals: UserGoals(dailyGoal: max(1, dailyGoal), goldGoal: max(2, goldGoal))
        )
    }

    private var clampedMainRatio: Double {
        progress.mainRatio.isFinite ? min(max(progress.mainRatio, 0.0), 1.0) : 0.0
    }

    private var clampedGoldRatio: Double {
        progress.goldRatio.isFinite ? min(max(progress.goldRatio, 0.0), 1.0) : 0.0
    }

    public var body: some View {
        let currentProgress = progress
        let mainRatio = clampedMainRatio
        let goldRatio = clampedGoldRatio
        let isGoldReached = currentProgress.tier == .goldReached

        GeometryReader { proxy in
            let size = max(0, min(proxy.size.width, proxy.size.height))
            if size > 0 {
                let tickOuterRadius = size / 2.0 - max(1.0, size * 0.01)
                let majorTickLength = max(compact ? 3.0 : 4.0, size * (compact ? 0.036 : 0.042))
                let minorTickLength = max(compact ? 1.8 : 2.5, size * (compact ? 0.020 : 0.024))
                let tickGap = max(compact ? 1.8 : 3.0, size * (compact ? 0.016 : 0.018))

                let outerLineWidth = max(compact ? 6.0 : 8.0, size * (compact ? 0.068 : 0.056))
                let outerDiameter = max(1.0, (tickOuterRadius - majorTickLength - tickGap) * 2.0 - outerLineWidth)

                let ringGap = max(compact ? 2.5 : 4.0, size * (compact ? 0.022 : 0.026))
                let innerLineWidth = max(compact ? 3.5 : 4.5, outerLineWidth * (compact ? 0.56 : 0.58))
                let innerDiameter = max(1.0, outerDiameter - outerLineWidth - ringGap * 2.0 - innerLineWidth)

                let centerAperture = max(0, innerDiameter - innerLineWidth)

                ZStack {
                    tickMarksCanvas(
                        size: size,
                        outerRadius: tickOuterRadius,
                        majorLength: majorTickLength,
                        minorLength: minorTickLength,
                        isGoldReached: isGoldReached
                    )

                    // Outer daily-goal ring (0 -> dailyGoal)
                    Circle()
                        .stroke(
                            Color.white.opacity(0.09),
                            style: StrokeStyle(lineWidth: outerLineWidth, lineCap: .round)
                        )
                        .frame(width: outerDiameter, height: outerDiameter)

                    Circle()
                        .trim(from: 0, to: mainRatio)
                        .stroke(
                            ChronoColorScale.progressColor(for: mainRatio),
                            style: StrokeStyle(lineWidth: outerLineWidth, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: outerDiameter, height: outerDiameter)
                        .opacity(mainRatio > 0.001 ? 1 : 0)
                        .animation(reduceMotion || compact ? nil : .easeOut(duration: 0.45), value: mainRatio)

                    // Inner bonus Gold ring (dailyGoal -> goldGoal)
                    Circle()
                        .stroke(
                            ChronoColorScale.goldAccent.opacity(0.14),
                            style: StrokeStyle(lineWidth: innerLineWidth, lineCap: .round)
                        )
                        .frame(width: innerDiameter, height: innerDiameter)

                    Circle()
                        .trim(from: 0, to: goldRatio)
                        .stroke(
                            ChronoColorScale.goldGradient,
                            style: StrokeStyle(lineWidth: innerLineWidth, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: innerDiameter, height: innerDiameter)
                        .opacity(goldRatio > 0.001 ? 1 : 0)
                        .animation(reduceMotion || compact ? nil : .easeOut(duration: 0.45), value: goldRatio)

                    if showCenterLabels && centerAperture > 0 {
                        centerLabels(
                            aperture: centerAperture,
                            size: size,
                            percentage: currentProgress.percentage,
                            isGoldReached: isGoldReached
                        )
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityHidden(!showCenterLabels)
        .accessibilityLabel(accessibilitySummary(for: currentProgress))
    }

    private func tickMarksCanvas(
        size: CGFloat,
        outerRadius: CGFloat,
        majorLength: CGFloat,
        minorLength: CGFloat,
        isGoldReached: Bool
    ) -> some View {
        Canvas { context, canvasSize in
            let center = CGPoint(x: canvasSize.width / 2.0, y: canvasSize.height / 2.0)
            let majorWidth = max(1.1, size * 0.0085)
            let minorWidth = max(0.7, size * 0.0045)

            for tick in 0..<60 {
                let isMajor = tick % 5 == 0
                let angle = (Double(tick) / 60.0) * (2.0 * .pi) - (.pi / 2.0)
                let innerRadius = max(0, outerRadius - (isMajor ? majorLength : minorLength))

                var path = Path()
                path.move(
                    to: CGPoint(
                        x: center.x + CGFloat(cos(angle)) * innerRadius,
                        y: center.y + CGFloat(sin(angle)) * innerRadius
                    )
                )
                path.addLine(
                    to: CGPoint(
                        x: center.x + CGFloat(cos(angle)) * outerRadius,
                        y: center.y + CGFloat(sin(angle)) * outerRadius
                    )
                )

                let color = isGoldReached
                    ? ChronoColorScale.goldAccent.opacity(0.55)
                    : Color.white.opacity(isMajor ? 0.24 : 0.14)

                context.stroke(
                    path,
                    with: .color(color),
                    style: StrokeStyle(lineWidth: isMajor ? majorWidth : minorWidth, lineCap: .round)
                )
            }
        }
    }

    private func centerLabels(
        aperture: CGFloat,
        size: CGFloat,
        percentage: Int,
        isGoldReached: Bool
    ) -> some View {
        let goldFontSize = max(7.0, size * (compact ? 0.062 : 0.044))
        let stepsFontSize = max(14.0, size * (compact ? 0.195 : 0.175))
        let percentFontSize = max(9.0, size * (compact ? 0.092 : 0.066))

        return VStack(spacing: max(1.0, size * (compact ? 0.012 : 0.016))) {
            if isGoldReached {
                Text("GOLD")
                    .font(.system(size: goldFontSize, weight: .semibold))
                    .tracking(compact ? 1.2 : 2.0)
                    .foregroundStyle(ChronoColorScale.goldAccent)
                    .lineLimit(1)
            }

            Text(ChronoColorScale.formatSteps(safeSteps))
                .font(.system(size: stepsFontSize, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(ChronoColorScale.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.55)

            if showPercentageInCenter {
                Text("\(percentage)%")
                    .font(.system(size: percentFontSize, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.secondaryText)
                    .lineLimit(1)
            }
        }
        .frame(width: aperture * 0.88)
    }

    private func accessibilitySummary(for progress: DailyProgress) -> String {
        let base = "\(ChronoColorScale.formatSteps(safeSteps)) pas, \(progress.percentage) % de l'objectif quotidien"
        switch progress.tier {
        case .goldReached:
            return "\(base), jour doré atteint"
        case .goalReached:
            return "\(base), objectif atteint"
        case .inProgress:
            return base
        }
    }
}
