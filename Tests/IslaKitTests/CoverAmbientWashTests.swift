import AppKit
import XCTest
@testable import IslaKit

/// The whispered album-art ambient wash over the open player and lyric stage:
/// honours Reduce Transparency, Increase Contrast, and stays invisible for
/// greyscale or missing covers so obsidian black never gets a grey haze.
final class CoverAmbientWashTests: XCTestCase {
    private let vividBlue = NSColor(srgbRed: 0.25, green: 0.55, blue: 0.95, alpha: 1)

    func testChromaticCoverCastsRestrainedWashUnderNormalAppearance() {
        let opacity = CoverAmbientWash.effectiveOpacity(
            tint: vividBlue,
            peakOpacity: CoverAmbientWash.playerPeakOpacity,
            reduceTransparency: false,
            increaseContrast: false
        )
        XCTAssertEqual(opacity, CoverAmbientWash.playerPeakOpacity, accuracy: 1e-9)
        XCTAssertLessThanOrEqual(opacity, CoverAmbientWash.maximumPeakOpacity)
    }

    func testReduceTransparencyAndIncreaseContrastSuppressWash() {
        XCTAssertEqual(
            CoverAmbientWash.effectiveOpacity(
                tint: vividBlue, peakOpacity: 0.14, reduceTransparency: true, increaseContrast: false
            ),
            0
        )
        XCTAssertEqual(
            CoverAmbientWash.effectiveOpacity(
                tint: vividBlue, peakOpacity: 0.14, reduceTransparency: false, increaseContrast: true
            ),
            0
        )
    }

    func testFallbackWhiteAndGreyscaleCoversCastNoGreyHaze() {
        XCTAssertEqual(
            CoverAmbientWash.effectiveOpacity(
                tint: CoverTint.fallback.nsColor, peakOpacity: 0.14, reduceTransparency: false, increaseContrast: false
            ),
            0
        )
        let neutralGrey = NSColor(srgbRed: 0.6, green: 0.6, blue: 0.6, alpha: 1)
        XCTAssertEqual(
            CoverAmbientWash.effectiveOpacity(
                tint: neutralGrey, peakOpacity: 0.14, reduceTransparency: false, increaseContrast: false
            ),
            0
        )
    }

    func testPeakOpacityIsClampedToPreserveTextContrast() {
        let clamped = CoverAmbientWash.effectiveOpacity(
            tint: vividBlue, peakOpacity: 0.8, reduceTransparency: false, increaseContrast: false
        )
        XCTAssertEqual(clamped, CoverAmbientWash.maximumPeakOpacity, accuracy: 1e-9)
    }
}
