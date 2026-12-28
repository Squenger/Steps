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
}
