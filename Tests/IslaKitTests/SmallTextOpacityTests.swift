import XCTest
@testable import IslaKit

/// Small text never goes under 0.50 (design canvas, 2026-12-10): the labels
/// that were 0.40 and the advice that was 0.45 read as dim on the island's
/// black. Every alert and player label the canvas draws is listed here, so a
/// new one that dims below the floor is a failing line and not a review
/// comment.
final class SmallTextOpacityTests: XCTestCase {
    func testNoSmallLabelOnTheIslandOrThePlayerIsUnderHalf() {
        let labels: [(String, Double)] = [
            ("Headphones' Connected", HeadphonesAlertLayout.connectedOpacity),
            ("the player's elapsed and remaining times", Theme.playerTimeOpacity(increaseContrast: false)),
            ("Timer Done's Done", LiveActivityLayout.doneLabelOpacity),
            ("the battery alerts' line", BatteryAlertLayout.detailOpacity),
            ("the update alert's line", UpdateAlertLayout.detailOpacity),
        ]
        for (name, opacity) in labels {
            XCTAssertGreaterThanOrEqual(opacity, 0.50, name)
        }
    }
}
