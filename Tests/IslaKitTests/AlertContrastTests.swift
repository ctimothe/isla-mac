import SwiftUI
import XCTest
@testable import IslaKit

/// The contrast the coloured alerts hold: Install's white word on its blue at
/// every setting, and the battery alerts once Increase Contrast is on, with
/// the footage's own colours untouched while it is off.
@MainActor
final class AlertContrastTests: XCTestCase {
    private typealias RGB = BatteryPulse.RGB

    private func luminance(_ colour: RGB) -> Double {
        func linear(_ channel: Double) -> Double {
            channel <= 0.03928 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(colour.r) + 0.7152 * linear(colour.g) + 0.0722 * linear(colour.b)
    }

    private func ratio(_ a: RGB, _ b: RGB) -> Double {
        let (first, second) = (luminance(a), luminance(b))
        return (max(first, second) + 0.05) / (min(first, second) + 0.05)
    }

    private func colours(
        _ state: BatteryPill.State, elapsed: TimeInterval? = nil, contrast: Bool
    ) -> BatteryPill.Colours {
        BatteryPill.colours(for: state, elapsed: elapsed, lowPowerElapsed: nil, increaseContrast: contrast)
    }

    // MARK: Install

    func testInstallsWhiteWordClearsAAOnItsBlue() {
        let white = RGB(0xFFFFFF)
        XCTAssertLessThan(ratio(white, RGB(0x0A84FF)), 4.5, "the system blue, which is why Install has its own")
        XCTAssertGreaterThanOrEqual(ratio(white, Theme.updateInstallRGB), 4.5)
        XCTAssertEqual(UpdateAlertLayout.defaultFillOpacity, 1, "solid, so the ratio is the blue's own")
        // Darkened no further than it takes, and still a shape on the black.
        XCTAssertLessThan(ratio(white, Theme.updateInstallRGB), 4.6)
        XCTAssertGreaterThanOrEqual(ratio(Theme.updateInstallRGB, RGB(0x000000)), 3)
    }

    // MARK: The battery alerts

    func testIncreaseContrastStrengthensTheBatteryAlertsWords() {
        XCTAssertEqual(BatteryAlertLayout.titleOpacity(increaseContrast: false), BatteryAlertLayout.titleOpacity)
        XCTAssertEqual(BatteryAlertLayout.detailOpacity(increaseContrast: false), BatteryAlertLayout.detailOpacity)
        XCTAssertEqual(BatteryAlertLayout.titleOpacity(increaseContrast: true), 1)
        XCTAssertGreaterThanOrEqual(
            Theme.contrast(textOpacity: BatteryAlertLayout.detailOpacity(increaseContrast: true), overGrey: 0), 7
        )
    }

    func testTheMeasuredColoursStandWithoutIncreaseContrast() {
        let low = colours(.low, contrast: false)
        XCTAssertEqual(low.pill, RGB(0x2D0F0F))
        XCTAssertEqual(low.body, [RGB(0x861F25), RGB(0x7B1D23)])
        XCTAssertEqual(low.nub, RGB(0x791B21))
        XCTAssertEqual(low.bar, RGB(0xFF4450))
        XCTAssertNil(low.edge)
        let full = colours(.full, contrast: false)
        XCTAssertEqual(full.bar, RGB(0x30D158))
        XCTAssertNil(full.edge)
    }

    /// 3:1 is WCAG's floor for a drawing that carries meaning (1.4.11): the
    /// battery against its capsule and the level against the battery, at every
    /// moment of the flash.
    func testIncreaseContrastMakesTheBatteryReadAgainstItsPill() throws {
        var moments: [BatteryPill.Colours] = [colours(.low, contrast: true), colours(.full, contrast: true)]
        for step in 0...40 {
            let elapsed = BatteryPulse.delay + Double(step) * BatteryPulse.period / 40
            moments.append(colours(.low, elapsed: elapsed, contrast: true))
        }
        for drawn in moments {
            let edge = try XCTUnwrap(drawn.edge)
            XCTAssertGreaterThanOrEqual(ratio(edge, drawn.pill), 3)
            XCTAssertGreaterThanOrEqual(ratio(drawn.nub, drawn.pill), 3)
            for body in drawn.body {
                XCTAssertGreaterThanOrEqual(ratio(drawn.bar, body), 3)
            }
        }
    }

    func testLowPowerModeIsPastTheFloorAtEitherSetting() {
        for contrast in [false, true] {
            let drawn = colours(.lowPowerMode, contrast: contrast)
            XCTAssertGreaterThanOrEqual(ratio(drawn.pill, drawn.body[0]), 7)
            XCTAssertGreaterThanOrEqual(ratio(drawn.bar, drawn.body[0]), 7)
            XCTAssertNil(drawn.edge)
        }
    }
}
