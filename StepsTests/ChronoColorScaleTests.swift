import XCTest
@testable import Steps

final class ChronoColorScaleTests: XCTestCase {
    func testProgressHueAnchorsClampingAndMonotonicity() {
        XCTAssertEqual(ChronoColorScale.progressHue(for: 0.0), 6.0, accuracy: 0.0001)
        XCTAssertEqual(ChronoColorScale.progressHue(for: 0.55), 38.0, accuracy: 0.0001)
        XCTAssertEqual(ChronoColorScale.progressHue(for: 1.0), 145.0, accuracy: 0.0001)

        XCTAssertEqual(ChronoColorScale.progressHue(for: -0.5), 6.0, accuracy: 0.0001)
        XCTAssertEqual(ChronoColorScale.progressHue(for: 1.8), 145.0, accuracy: 0.0001)
        XCTAssertEqual(ChronoColorScale.progressHue(for: .nan), 6.0, accuracy: 0.0001)
        XCTAssertEqual(ChronoColorScale.progressHue(for: .infinity), 6.0, accuracy: 0.0001)
        XCTAssertEqual(ChronoColorScale.progressHue(for: -.infinity), 6.0, accuracy: 0.0001)

        let ratios = [0.0, 0.25, 0.55, 0.75, 1.0]
        let hues = ratios.map { ChronoColorScale.progressHue(for: $0) }
        for index in 1..<hues.count {
            XCTAssertLessThan(hues[index - 1], hues[index])
        }
    }

    func testProgressRGBBoundsDominantChannelsAndNonFiniteSafety() {
        let samples: [Double] = [-0.5, 0.0, 0.25, 0.55, 0.75, 1.0, 2.0, .nan, .infinity, -.infinity]
        for ratio in samples {
            let rgb = ChronoColorScale.progressRGB(for: ratio)
            XCTAssertTrue(rgb.red.isFinite && (0.0...1.0).contains(rgb.red))
            XCTAssertTrue(rgb.green.isFinite && (0.0...1.0).contains(rgb.green))
            XCTAssertTrue(rgb.blue.isFinite && (0.0...1.0).contains(rgb.blue))
        }

        let start = ChronoColorScale.progressRGB(for: 0.0)
        XCTAssertGreaterThan(start.red, start.green)
        XCTAssertGreaterThan(start.red, start.blue)

        let end = ChronoColorScale.progressRGB(for: 1.0)
        XCTAssertGreaterThan(end.green, end.red)
        XCTAssertGreaterThan(end.green, end.blue)

        XCTAssertEqual(ChronoColorScale.progressRGB(for: .nan), start)
        XCTAssertEqual(ChronoColorScale.progressRGB(for: .infinity), start)
        XCTAssertEqual(ChronoColorScale.progressRGB(for: -.infinity), start)
    }

    func testFormatStepsUsesASCIISpaceGrouping() {
        XCTAssertEqual(ChronoColorScale.formatSteps(0), "0")
        XCTAssertEqual(ChronoColorScale.formatSteps(999), "999")
        XCTAssertEqual(ChronoColorScale.formatSteps(7_600), "7 600")
        XCTAssertEqual(ChronoColorScale.formatSteps(10_420), "10 420")
        XCTAssertEqual(ChronoColorScale.formatSteps(15_450), "15 450")
        XCTAssertEqual(ChronoColorScale.formatSteps(1_000_000), "1 000 000")
        XCTAssertEqual(ChronoColorScale.formatSteps(-1_234), "-1 234")
    }

    func testHourlyProgressRatioAndHueBoundaries() {
        XCTAssertEqual(ChronoColorScale.hourlyProgressRatio(for: 0), 0.0, accuracy: 0.0001)
        XCTAssertEqual(ChronoColorScale.hourlyProgressRatio(for: 300), 0.0, accuracy: 0.0001)
        XCTAssertEqual(ChronoColorScale.hourlyProgressRatio(for: 1_150), 0.5, accuracy: 0.001)
        XCTAssertEqual(ChronoColorScale.hourlyProgressRatio(for: 2_000), 1.0, accuracy: 0.0001)
        XCTAssertEqual(ChronoColorScale.hourlyProgressRatio(for: 3_500), 1.0, accuracy: 0.0001)

        XCTAssertEqual(ChronoColorScale.hourlyHue(for: 300), 6.0, accuracy: 0.0001)
        XCTAssertEqual(ChronoColorScale.hourlyHue(for: 2_000), 145.0, accuracy: 0.0001)

        let samples = [300, 600, 1_000, 1_500, 2_000]
        let hues = samples.map { ChronoColorScale.hourlyHue(for: $0) }
        for index in 1..<hues.count {
            XCTAssertLessThan(hues[index - 1], hues[index])
        }

        let low = ChronoColorScale.hourlyRGB(for: 200)
        XCTAssertTrue(low.red.isFinite && (0.0...1.0).contains(low.red))
        XCTAssertTrue(low.green.isFinite && (0.0...1.0).contains(low.green))
        XCTAssertTrue(low.blue.isFinite && (0.0...1.0).contains(low.blue))
        XCTAssertGreaterThan(low.red, low.green)
        XCTAssertGreaterThan(low.red, low.blue)

        let high = ChronoColorScale.hourlyRGB(for: 2_200)
        XCTAssertTrue(high.red.isFinite && (0.0...1.0).contains(high.red))
        XCTAssertTrue(high.green.isFinite && (0.0...1.0).contains(high.green))
        XCTAssertTrue(high.blue.isFinite && (0.0...1.0).contains(high.blue))
        XCTAssertGreaterThan(high.green, high.red)
        XCTAssertGreaterThan(high.green, high.blue)
    }

    func testFormatKilometers() {
        XCTAssertEqual(ChronoColorScale.formatKilometers(0), "0,0 km")
        XCTAssertEqual(ChronoColorScale.formatKilometers(-50), "0,0 km")
        XCTAssertEqual(ChronoColorScale.formatKilometers(5_840), "5,8 km")
        XCTAssertEqual(ChronoColorScale.formatKilometers(52_410), "52,4 km")
        XCTAssertEqual(ChronoColorScale.formatKilometers(.nan), "0,0 km")
    }

    func testStepCountColorForTier() {
        XCTAssertEqual(ChronoColorScale.stepCountColor(for: DailyTier.inProgress), ChronoColorScale.primaryText)
        XCTAssertEqual(
            ChronoColorScale.stepCountColor(for: DailyTier.inProgress, defaultColor: ChronoColorScale.secondaryText),
            ChronoColorScale.secondaryText
        )
        XCTAssertEqual(ChronoColorScale.stepCountColor(for: DailyTier.goalReached), ChronoColorScale.goalGreen)
        XCTAssertEqual(
            ChronoColorScale.stepCountColor(for: DailyTier.goalReached, defaultColor: ChronoColorScale.secondaryText),
            ChronoColorScale.goalGreen
        )
        XCTAssertEqual(ChronoColorScale.stepCountColor(for: DailyTier.goldReached), ChronoColorScale.goldAccent)
        XCTAssertEqual(
            ChronoColorScale.stepCountColor(for: DailyTier.goldReached, defaultColor: ChronoColorScale.secondaryText),
            ChronoColorScale.goldAccent
        )
    }

    func testDialWellTokensAreDistinct() {
        XCTAssertNotEqual(ChronoColorScale.dialWell, ChronoColorScale.dialWellDeep)
    }
}
