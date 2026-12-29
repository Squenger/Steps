import SwiftUI

public struct HourlyHistogramView: View {
    public let buckets: [HourlyStepBucket]
    public let isLoading: Bool
    public var title: String
    public var currentHour: Int?

    @State private var selectedHour: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        buckets: [HourlyStepBucket],
        isLoading: Bool = false,
        title: String = "ACTIVITÉ PAR HEURE",
        currentHour: Int? = nil
    ) {
        self.buckets = buckets
        self.isLoading = isLoading
        self.title = title
        self.currentHour = currentHour
    }

    private var normalizedBuckets: [HourlyStepBucket] {
        var stepsByHour = Array(repeating: 0, count: 24)
        for bucket in buckets where (0..<24).contains(bucket.hour) {
            stepsByHour[bucket.hour] = max(0, bucket.steps)
        }
        return (0..<24).map { HourlyStepBucket(hour: $0, steps: stepsByHour[$0]) }
    }

    public var body: some View {
        let slots = normalizedBuckets
        let totalSteps = slots.reduce(0) { $0 + $1.steps }
        let peakBucket = slots.max { $0.steps < $1.steps }
        let peakSteps = peakBucket?.steps ?? 0
        let scaleMax = Double(max(ChronoColorScale.hourlyHighThreshold + 200, peakSteps))

        VStack(alignment: .leading, spacing: 0) {
            headerRow(slots: slots, totalSteps: totalSteps, peakBucket: peakBucket)
                .padding(.bottom, 12)

            chartBody(slots: slots, scaleMax: scaleMax)
                .frame(height: 112)

            xAxisRow
                .padding(.top, 10)

            legendRow
                .padding(.top, 10)
        }
        .onChange(of: buckets) { _, _ in
            selectedHour = nil
        }
    }

    private func headerRow(
        slots: [HourlyStepBucket],
        totalSteps: Int,
        peakBucket: HourlyStepBucket?
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .tracking(1.5)
                .foregroundStyle(ChronoColorScale.secondaryText)
                .lineLimit(1)

            Spacer(minLength: 8)

            headerTrailingView(slots: slots, totalSteps: totalSteps, peakBucket: peakBucket)
        }
    }

    @ViewBuilder
    private func headerTrailingView(
        slots: [HourlyStepBucket],
        totalSteps: Int,
        peakBucket: HourlyStepBucket?
    ) -> some View {
        if let selected = selectedHour, slots.indices.contains(selected) {
            let bucket = slots[selected]
            let nextHour = (selected + 1) % 24
            let valueColor = bucket.steps > 0
                ? ChronoColorScale.hourlyColor(for: bucket.steps)
                : ChronoColorScale.secondaryText

            Text("\(selected)h – \(nextHour)h • \(ChronoColorScale.formatSteps(bucket.steps)) pas")
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        } else if isLoading && totalSteps == 0 {
            Text("Chargement...")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(ChronoColorScale.tertiaryText)
                .lineLimit(1)
        } else if let peak = peakBucket, peak.steps > 0 {
            Text("Pic \(peak.hour)h • \(ChronoColorScale.formatSteps(peak.steps))")
                .font(.system(size: 12, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(ChronoColorScale.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        } else {
            Text("Aucune donnée")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(ChronoColorScale.tertiaryText)
                .lineLimit(1)
        }
    }

    private func chartBody(slots: [HourlyStepBucket], scaleMax: Double) -> some View {
        GeometryReader { proxy in
            let chartHeight = max(0, proxy.size.height)
            let chartWidth = max(0, proxy.size.width)

            if chartHeight > 0 && chartWidth > 0 {
                let thresholdRatio = CGFloat(Double(ChronoColorScale.hourlyHighThreshold) / scaleMax)
                let thresholdY = chartHeight * (1.0 - thresholdRatio)

                ZStack(alignment: .bottom) {
                    referenceLine(width: chartWidth, y: thresholdY)

                    HStack(alignment: .bottom, spacing: 3) {
                        ForEach(slots) { bucket in
                            barColumn(bucket: bucket, chartHeight: chartHeight, scaleMax: scaleMax)
                        }
                    }
                    .frame(width: chartWidth, height: chartHeight, alignment: .bottom)
                }
                .frame(width: chartWidth, height: chartHeight)
            }
        }
    }

    private func referenceLine(width: CGFloat, y: CGFloat) -> some View {
        ZStack(alignment: .topTrailing) {
            Path { path in
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: width, y: y))
            }
            .stroke(
                Color.white.opacity(0.10),
                style: StrokeStyle(lineWidth: 1, dash: [3, 3])
            )

            Text("2k")
                .font(.system(size: 10, weight: .regular))
                .monospacedDigit()
                .foregroundStyle(ChronoColorScale.tertiaryText)
                .padding(.top, max(0, y - 13))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func barColumn(
        bucket: HourlyStepBucket,
        chartHeight: CGFloat,
        scaleMax: Double
    ) -> some View {
        let isSelected = selectedHour == bucket.hour
        let isDimmed = selectedHour != nil && !isSelected
        let isCurrent = currentHour == bucket.hour
        let showCurrentDot = isCurrent && selectedHour == nil

        return Button {
            let nextSelection = isSelected ? nil : bucket.hour
            if reduceMotion {
                selectedHour = nextSelection
            } else {
                withAnimation(.easeOut(duration: 0.25)) {
                    selectedHour = nextSelection
                }
            }
        } label: {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                barShape(
                    steps: bucket.steps,
                    chartHeight: chartHeight,
                    scaleMax: scaleMax,
                    isSelected: isSelected,
                    isCurrent: isCurrent
                )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .opacity(isDimmed ? 0.42 : 1.0)
            .overlay(alignment: .bottom) {
                if showCurrentDot {
                    Circle()
                        .fill(ChronoColorScale.primaryText.opacity(0.6))
                        .frame(width: 3, height: 3)
                        .offset(y: 6)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: bucket.steps)
        .accessibilityLabel("\(bucket.hour) heures : \(bucket.steps) pas")
        .accessibilityValue(isSelected ? "Sélectionné" : "")
    }

    @ViewBuilder
    private func barShape(
        steps: Int,
        chartHeight: CGFloat,
        scaleMax: Double,
        isSelected: Bool,
        isCurrent: Bool
    ) -> some View {
        if steps == 0 {
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(
                    isSelected
                        ? Color.white.opacity(0.32)
                        : Color.white.opacity(isCurrent ? 0.24 : 0.08)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .strokeBorder(isSelected ? Color.white : Color.clear, lineWidth: 1)
                )
                .frame(height: 3)
        } else {
            let ratio = min(max(Double(steps) / scaleMax, 0.0), 1.0)
            let barHeight = max(6, chartHeight * CGFloat(ratio))
            let barColor = ChronoColorScale.hourlyColor(for: steps)

            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [barColor, barColor.opacity(0.68)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .strokeBorder(isSelected ? Color.white : Color.clear, lineWidth: 1)
                )
                .frame(height: barHeight)
        }
    }

    private var xAxisRow: some View {
        HStack(spacing: 0) {
            Text("0h")
            Spacer(minLength: 0)
            Text("6h")
            Spacer(minLength: 0)
            Text("12h")
            Spacer(minLength: 0)
            Text("18h")
            Spacer(minLength: 0)
            Text("23h")
        }
        .font(.system(size: 10, weight: .regular))
        .monospacedDigit()
        .foregroundStyle(ChronoColorScale.tertiaryText)
        .accessibilityHidden(true)
    }

    private var legendRow: some View {
        HStack(spacing: 8) {
            Text("≤ 300")
                .font(.system(size: 10, weight: .regular))
                .monospacedDigit()
                .foregroundStyle(ChronoColorScale.tertiaryText)

            Capsule()
                .fill(
                    LinearGradient(
                        colors: [
                            ChronoColorScale.hourlyColor(for: 300),
                            ChronoColorScale.hourlyColor(for: 1_150),
                            ChronoColorScale.hourlyColor(for: 2_000)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(height: 3)
                .accessibilityHidden(true)

            Text("≥ 2 000 pas/h")
                .font(.system(size: 10, weight: .regular))
                .monospacedDigit()
                .foregroundStyle(ChronoColorScale.tertiaryText)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Échelle horaire : rouge à 300 pas ou moins, vert à 2 000 pas par heure ou plus")
    }
}
