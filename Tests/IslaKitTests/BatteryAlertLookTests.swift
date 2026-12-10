import AppKit
import SwiftUI
import XCTest
@testable import IslaKit

/// What Battery Low and Full Battery say and draw (spec §5.6, design canvas
/// 2026-12-10): the iPhone's wording, its pill and its pulse, inside Isla's
/// box under the notch.
@MainActor
final class BatteryAlertLookTests: XCTestCase {
    private let low = AmbientActivity.batteryLow(level: 18, lowPowerMode: false)
    private let lowInLowPower = AmbientActivity.batteryLow(level: 18, lowPowerMode: true)
    private let full = AmbientActivity.batteryFull(level: 100)

    // MARK: Words and the click

    func testTheTitleIsTheLevelAndTheLineSaysWhatAClickDoes() {
        XCTAssertEqual(BatteryAlertView.title(for: low), "18% Battery")
        XCTAssertEqual(BatteryAlertView.title(for: full), "100% Battery")
        XCTAssertEqual(BatteryAlertView.detail(for: low, lowPowerMode: false), "Click to open Battery settings.")
        XCTAssertEqual(BatteryAlertView.detail(for: low, lowPowerMode: true), "Low Power Mode is on.")
        XCTAssertEqual(BatteryAlertView.detail(for: full, lowPowerMode: false), "You can unplug the charger.")
    }

    func testOnlyBatteryLowWithLowPowerModeOffOpensBatterySettings() {
        XCTAssertEqual(low.clickOpens(lowPowerModeNow: false), AmbientActivity.batterySettingsURL)
        XCTAssertNil(low.clickOpens(lowPowerModeNow: true), "switched on while the alert showed")
        XCTAssertNil(lowInLowPower.clickOpens(lowPowerModeNow: true), "on as it arrived: nothing left to click")
        XCTAssertEqual(
            lowInLowPower.clickOpens(lowPowerModeNow: false), AmbientActivity.batterySettingsURL,
            "switched off while the alert showed: the line says Battery settings again, and so does the click"
        )
        XCTAssertNil(full.clickOpens(lowPowerModeNow: false))
        XCTAssertNil(AmbientActivity.headphones(name: "AirPods", symbol: "airpods").clickOpens(lowPowerModeNow: false))
        XCTAssertEqual(AmbientActivity.batterySettingsURL.scheme, "x-apple.systempreferences")
    }

    // MARK: Shape and layout

    func testBatteryLowIsMediumAndFullBatteryIsSmall() {
        XCTAssertEqual(ExpandedAlertShape.batteryLow.reference, CGSize(width: 336, height: 120))
        XCTAssertEqual(ExpandedAlertShape.batteryLow.topRadius, 24)
        XCTAssertEqual(ExpandedAlertShape.batteryLow.bottomRadius, 36)
        XCTAssertEqual(ExpandedAlertShape.batteryFull.reference, CGSize(width: 306, height: 108))
        XCTAssertEqual(ExpandedAlertShape.batteryFull.topRadius, 18)
        XCTAssertEqual(ExpandedAlertShape.batteryFull.bottomRadius, 36)
    }

    /// On every notch the island draws, the pill sits inside the box, clear of
    /// the text, and the longest line — the Russian — fits its three lines
    /// above the box's bottom.
    func testThePillAndTheLongestLineFitTheBox() {
        let font = NSFont.systemFont(ofSize: BatteryAlertLayout.detailSize, weight: .medium)
        let lines = ["Нажмите, чтобы открыть настройки аккумулятора.", "Режим энергосбережения включен.",
                     "Зарядное устройство можно отключить.", "Click to open Battery settings."]
        for (layout, activity) in [(BatteryAlertLayout.low, low), (BatteryAlertLayout.full, full)] {
            for notch in [CGSize(width: 180, height: 32), CGSize(width: 200, height: 38), CGSize(width: 240, height: 38)] {
                let size = NotchViewModel.ambientBodySize(activity, notchSize: notch, bodyWidth: 620)
                let pill = layout.pillFrame(islandWidth: size.width, notchHeight: notch.height)
                XCTAssertGreaterThanOrEqual(pill.minY, notch.height, "the pill hangs below the notch")
                XCTAssertLessThanOrEqual(pill.maxY, size.height, "the pill inside the box")
                XCTAssertLessThanOrEqual(pill.maxX, size.width)
                let width = layout.textWidth(islandWidth: size.width, notchHeight: notch.height)
                XCTAssertLessThanOrEqual(layout.textLeading + width + BatteryAlertLayout.textToPill, pill.minX + 0.001)
                for line in lines {
                    let box = (line as NSString).boundingRect(
                        with: CGSize(width: width, height: 1000), options: [.usesLineFragmentOrigin],
                        attributes: [.font: font]
                    )
                    let lineCount = Int((box.height / font.boundingRectForFont.height).rounded(.up))
                    XCTAssertLessThanOrEqual(lineCount, BatteryAlertLayout.detailLineLimit, line)
                    let bottom = layout.detailBaseline(notchHeight: notch.height) - font.ascender + box.height
                    XCTAssertLessThanOrEqual(bottom, size.height - 8, "\(line) at \(notch)")
                }
            }
        }
    }

    // MARK: The pulse

    func testOneRingEveryTwoSecondsBornAsTheBarsOutlineAndRoundByOnePointOneEight() throws {
        let h = BatteryPillLayout.barHeight
        XCTAssertNil(BatteryPulse.ring(elapsed: BatteryPulse.delay - 0.01), "nothing until the alert has settled")
        let birth = try XCTUnwrap(BatteryPulse.ring(elapsed: BatteryPulse.delay))
        XCTAssertEqual(birth.opacity, 0)
        XCTAssertEqual(birth.halfSize.width, 0.33 * h, accuracy: 0.001)
        XCTAssertGreaterThan(birth.halfSize.height, birth.halfSize.width, "the bar's tall outline")
        let full = try XCTUnwrap(BatteryPulse.ring(elapsed: BatteryPulse.delay + 0.5))
        XCTAssertEqual(full.opacity, 1)
        let round = try XCTUnwrap(BatteryPulse.ring(elapsed: BatteryPulse.delay + 1.18))
        XCTAssertEqual(round.halfSize.width, round.halfSize.height, accuracy: 0.001)
        XCTAssertEqual(round.roundness, 1, accuracy: 0.001)
        let gone = try XCTUnwrap(BatteryPulse.ring(elapsed: BatteryPulse.delay + 1.9))
        XCTAssertEqual(gone.opacity, 0, "about 0.2 s of stillness before the next")
        let next = try XCTUnwrap(BatteryPulse.ring(elapsed: BatteryPulse.delay + 2.5))
        XCTAssertEqual(next, full, "the period is 2.0 s")
        // The ring's widest stays inside the 40 pt pill, as the footage's does.
        XCTAssertLessThan(1.36 * h, BatteryPillLayout.size.height / 2)
    }

    func testTheBarFlashesPinkWithEachRingAndNeverChangesSize() {
        XCTAssertEqual(BatteryPulse.barColour(elapsed: 0), BatteryPulse.RGB(0xFF4450))
        XCTAssertEqual(BatteryPulse.barColour(elapsed: BatteryPulse.delay + 0.5), BatteryPulse.RGB(0xFE979F))
        XCTAssertEqual(BatteryPulse.barColour(elapsed: BatteryPulse.delay + 1.9), BatteryPulse.RGB(0xFF4450))
        XCTAssertEqual(BatteryPillLayout.bar(for: .low).size, BatteryPillLayout.barSize)
    }

    func testLowPowerModeSettlesOnYellowInHalfASecond() {
        XCTAssertEqual(BatteryPulse.sample(BatteryPulse.lowPowerPill, at: 0), BatteryPulse.RGB(0x2D0F0F))
        XCTAssertEqual(BatteryPulse.sample(BatteryPulse.lowPowerPill, at: 0.5), BatteryPulse.RGB(0xFDBD38))
        XCTAssertEqual(BatteryPulse.sample(BatteryPulse.lowPowerBar, at: 0.5), BatteryPulse.RGB(0xFDBD3A))
        XCTAssertEqual(BatteryPulse.sample(BatteryPulse.lowPowerBody, at: 0.4), BatteryPulse.RGB(0x000000))
        // A fast start: past half-way in the red channel by 0.1 s.
        let early = BatteryPulse.sample(BatteryPulse.lowPowerPill, at: 0.1).r
        XCTAssertGreaterThan(early, (0x2D + (0xFD - 0x2D) / 2) / 255.0 - 0.05)
        let bar = BatteryPillLayout.bar(for: .lowPowerMode)
        XCTAssertEqual(bar.width, BatteryPillLayout.barSize.width * 1.19, accuracy: 0.001)
        XCTAssertEqual(bar.height, BatteryPillLayout.barSize.height * 0.95, accuracy: 0.001)
    }

    func testThePillIsTheFootagesProportions() {
        XCTAssertEqual(BatteryPillLayout.size.width / BatteryPillLayout.size.height, 1386.0 / 917, accuracy: 0.001)
        XCTAssertEqual(BatteryPillLayout.body.width / BatteryPillLayout.size.width, 0.508, accuracy: 0.001)
        let body = BatteryPillLayout.body
        let nub = BatteryPillLayout.nub
        XCTAssertEqual(body.minX, BatteryPillLayout.size.width - nub.maxX, accuracy: 0.001, "body and nub centred")
        XCTAssertEqual(BatteryPillLayout.bar(for: .full).maxX, body.maxX - BatteryPillLayout.barInset, accuracy: 0.001)
    }

    func testEveryStateRenders() throws {
        for (activity, frozen) in [(low, 1.0), (lowInLowPower, 1.0), (full, 0.0)] {
            let size = NotchViewModel.ambientBodySize(activity, notchSize: CGSize(width: 200, height: 38), bodyWidth: 620)
            let view = BatteryAlertView(
                activity: activity, size: size, notchHeight: 38, reduceMotion: false,
                readLowPowerMode: { false }, frozenElapsedForTests: frozen
            )
            let renderer = ImageRenderer(content: view)
            XCTAssertNotNil(renderer.nsImage, "\(activity)")
        }
    }
}
