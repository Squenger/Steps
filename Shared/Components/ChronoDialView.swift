import SwiftUI

public enum ChronoDialTickStyle: Equatable, Sendable {
    case sixtyGraduations
    case twelveHours
}

public struct ChronoDialView: View {
    public let steps: Int
    public let dailyGoal: Int
    public let goldGoal: Int
    public var showCenterLabels: Bool
    public var compact: Bool
    public var showPercentageInCenter: Bool
    public var tickStyle: ChronoDialTickStyle
    public var wellColor: Color?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        steps: Int,
        dailyGoal: Int,
        goldGoal: Int,
        showCenterLabels: Bool = true,
        compact: Bool = false,
        showPercentageInCenter: Bool = true,
        tickStyle: ChronoDialTickStyle = .sixtyGraduations,
        wellColor: Color? = nil
    ) {
        self.steps = steps
        self.dailyGoal = dailyGoal
        self.goldGoal = goldGoal
        self.showCenterLabels = showCenterLabels
        self.compact = compact
        self.showPercentageInCenter = showPercentageInCenter
        self.tickStyle = tickStyle
        self.wellColor = wellColor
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

        GeometryReader { proxy in
            let size = max(0, min(proxy.size.width, proxy.size.height))
            if size > 0 {
                let metrics = dialMetrics(for: size)

                ZStack {
                    if let wellColor {
                        Circle()
                            .fill(wellColor)
                            .overlay(
                                Circle()
                                    .strokeBorder(Color.white.opacity(0.045), lineWidth: 1)
                            )
                            .frame(width: max(1, size - 2), height: max(1, size - 2))
                    }

                    tickMarksCanvas(
                        size: size,
                        outerRadius: metrics.tickOuterRadius,
                        majorLength: metrics.majorTickLength,
                        minorLength: metrics.minorTickLength,
                        tier: currentProgress.tier
                    )

                    // Outer daily-goal ring (0 -> dailyGoal)
                    Circle()
                        .stroke(
                            Color.white.opacity(0.09),
                            style: StrokeStyle(lineWidth: metrics.outerLineWidth, lineCap: .round)
                        )
                        .frame(width: metrics.outerDiameter, height: metrics.outerDiameter)

                    Circle()
                        .trim(from: 0, to: mainRatio)
                        .stroke(
                            ChronoColorScale.progressColor(for: mainRatio),
                            style: StrokeStyle(lineWidth: metrics.outerLineWidth, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: metrics.outerDiameter, height: metrics.outerDiameter)
                        .opacity(mainRatio > 0.001 ? 1 : 0)
                        .animation(reduceMotion || compact ? nil : .easeOut(duration: 0.45), value: mainRatio)

                    // Inner bonus Gold ring (dailyGoal -> goldGoal)
                    Circle()
                        .stroke(
                            ChronoColorScale.goldAccent.opacity(0.14),
                            style: StrokeStyle(lineWidth: metrics.innerLineWidth, lineCap: .round)
                        )
                        .frame(width: metrics.innerDiameter, height: metrics.innerDiameter)

                    Circle()
                        .trim(from: 0, to: goldRatio)
                        .stroke(
                            ChronoColorScale.goldGradient,
                            style: StrokeStyle(lineWidth: metrics.innerLineWidth, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: metrics.innerDiameter, height: metrics.innerDiameter)
                        .opacity(goldRatio > 0.001 ? 1 : 0)
                        .animation(reduceMotion || compact ? nil : .easeOut(duration: 0.45), value: goldRatio)

                    if showCenterLabels && metrics.centerAperture > 0 {
                        centerLabels(
                            aperture: metrics.centerAperture,
                            size: size,
                            percentage: currentProgress.percentage,
                            tier: currentProgress.tier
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

    private struct DialMetrics {
        let tickOuterRadius: CGFloat
        let majorTickLength: CGFloat
        let minorTickLength: CGFloat
        let outerLineWidth: CGFloat
        let innerLineWidth: CGFloat
        let outerDiameter: CGFloat
        let innerDiameter: CGFloat
        let centerAperture: CGFloat
    }

    private func dialMetrics(for size: CGFloat) -> DialMetrics {
        let tickOuterRadius = size / 2.0 - max(1.0, size * 0.01)
        let majorTickLength: CGFloat
        let minorTickLength: CGFloat
        let tickGap: CGFloat
        let outerLineWidth: CGFloat
        let ringGap: CGFloat
        let innerLineWidth: CGFloat

        switch tickStyle {
        case .twelveHours:
            majorTickLength = max(3.5, size * 0.040)
            minorTickLength = 0
            tickGap = max(2.2, size * 0.025)
            outerLineWidth = max(7.0, size * 0.080)
            ringGap = max(2.8, size * 0.029)
            innerLineWidth = max(4.0, outerLineWidth * 0.55)
        case .sixtyGraduations:
            majorTickLength = max(compact ? 3.0 : 4.0, size * (compact ? 0.036 : 0.042))
            minorTickLength = max(compact ? 1.8 : 2.5, size * (compact ? 0.020 : 0.024))
            tickGap = max(compact ? 1.8 : 3.0, size * (compact ? 0.016 : 0.018))
            outerLineWidth = max(compact ? 6.5 : 8.0, size * (compact ? 0.070 : 0.056))
            ringGap = max(compact ? 2.5 : 4.0, size * (compact ? 0.022 : 0.026))
            innerLineWidth = max(compact ? 3.8 : 4.5, outerLineWidth * (compact ? 0.57 : 0.58))
        }

        let outerDiameter = max(1.0, (tickOuterRadius - majorTickLength - tickGap) * 2.0 - outerLineWidth)
        let innerDiameter = max(1.0, outerDiameter - outerLineWidth - ringGap * 2.0 - innerLineWidth)
        let centerAperture = max(0, innerDiameter - innerLineWidth)

        return DialMetrics(
            tickOuterRadius: tickOuterRadius,
            majorTickLength: majorTickLength,
            minorTickLength: minorTickLength,
            outerLineWidth: outerLineWidth,
            innerLineWidth: innerLineWidth,
            outerDiameter: outerDiameter,
            innerDiameter: innerDiameter,
            centerAperture: centerAperture
        )
    }

    private func tickMarksCanvas(
        size: CGFloat,
        outerRadius: CGFloat,
        majorLength: CGFloat,
        minorLength: CGFloat,
        tier: DailyTier
    ) -> some View {
        let isGoldReached = tier == .goldReached

        return Canvas { context, canvasSize in
            let center = CGPoint(x: canvasSize.width / 2.0, y: canvasSize.height / 2.0)

            switch tickStyle {
            case .twelveHours:
                let topMarkerWidth = max(1.6, size * 0.013)
                let hourMarkerWidth = max(1.05, size * 0.0085)

                for tick in 0..<12 {
                    let isTop = tick == 0
                    let angle = (Double(tick) / 12.0) * (2.0 * .pi) - (.pi / 2.0)
                    let markerLength = isTop ? majorLength * 1.15 : majorLength * 0.80
                    let innerRadius = max(0, outerRadius - markerLength)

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

                    let color = isTop
                        ? ChronoColorScale.stepCountColor(for: tier, defaultColor: Color.white.opacity(0.48))
                        : (isGoldReached ? ChronoColorScale.goldAccent.opacity(0.42) : Color.white.opacity(0.20))

                    context.stroke(
                        path,
                        with: .color(color),
                        style: StrokeStyle(lineWidth: isTop ? topMarkerWidth : hourMarkerWidth, lineCap: .round)
                    )
                }

            case .sixtyGraduations:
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
    }

    private func centerLabels(
        aperture: CGFloat,
        size: CGFloat,
        percentage: Int,
        tier: DailyTier
    ) -> some View {
        let stepsFontSize = max(14.0, size * (compact ? 0.195 : 0.175))
        let percentFontSize = max(9.0, size * (compact ? 0.092 : 0.066))

        return VStack(spacing: max(1.0, size * (compact ? 0.012 : 0.016))) {
            Text(ChronoColorScale.formatSteps(safeSteps))
                .font(.system(size: stepsFontSize, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(ChronoColorScale.stepCountColor(for: tier))
                .lineLimit(1)
                .minimumScaleFactor(0.55)

            if showPercentageInCenter {
                Text("\(percentage)%")
                    .font(.system(size: percentFontSize, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(
                        ChronoColorScale.stepCountColor(for: tier, defaultColor: ChronoColorScale.secondaryText)
                    )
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
