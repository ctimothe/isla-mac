import AppKit
import SwiftUI
import XCTest
@testable import IslaKit

/// The player, the lyric stage's foot and the page dots, measured: small text
/// at 4.5:1, a control's shape at 3:1, and Increase Contrast reaching all of
/// them. They were flat constants, so the setting changed every label in
/// Settings and none of these.
@MainActor
final class PlayerContrastTests: XCTestCase {
    private func ratio(_ opacity: Double, over grey: Double = 0) -> Double {
        Theme.contrast(textOpacity: opacity, overGrey: grey)
    }

    func testThePlayersSmallTextClearsAAAtEverySetting() {
        for contrast in [false, true] {
            let labels: [(String, Double)] = [
                ("the title", Theme.playerTitleOpacity(increaseContrast: contrast)),
                ("the artist", Theme.playerArtistOpacity(increaseContrast: contrast)),
                ("the words sung", Theme.playerSungOpacity(isPlaying: true, increaseContrast: contrast)),
                ("the words sung, paused", Theme.playerSungOpacity(isPlaying: false, increaseContrast: contrast)),
                ("the words to come", Theme.playerUnsungOpacity(increaseContrast: contrast)),
                ("the times", Theme.playerTimeOpacity(increaseContrast: contrast)),
                ("the stage's artist", Theme.stageArtistOpacity(increaseContrast: contrast)),
            ]
            for (name, opacity) in labels {
                XCTAssertGreaterThanOrEqual(ratio(opacity), 4.5, "\(name), Increase Contrast \(contrast)")
            }
        }
        XCTAssertEqual(ratio(Theme.playerUnsungOpacity(increaseContrast: false)), 5.28, accuracy: 0.01)
    }

    /// The sweep still says where the voice is, and where it stopped.
    func testTheSungPartStandsOutPlayingAndPaused() {
        for contrast in [false, true] {
            let toCome = ratio(Theme.playerUnsungOpacity(increaseContrast: contrast))
            let playing = ratio(Theme.playerSungOpacity(isPlaying: true, increaseContrast: contrast))
            let paused = ratio(Theme.playerSungOpacity(isPlaying: false, increaseContrast: contrast))
            XCTAssertGreaterThan(playing, paused, "a pause steps the sung part back")
            XCTAssertGreaterThan(paused / toCome, 1.8, "Increase Contrast \(contrast)")
        }
    }

    func testIncreaseContrastRaisesEveryPlayerToken() {
        let tokens: [(String, (Bool) -> Double)] = [
            ("title", { Theme.playerTitleOpacity(increaseContrast: $0) }),
            ("artist", { Theme.playerArtistOpacity(increaseContrast: $0) }),
            ("sung", { Theme.playerSungOpacity(isPlaying: true, increaseContrast: $0) }),
            ("sung, paused", { Theme.playerSungOpacity(isPlaying: false, increaseContrast: $0) }),
            ("unsung", { Theme.playerUnsungOpacity(increaseContrast: $0) }),
            ("times", { Theme.playerTimeOpacity(increaseContrast: $0) }),
            ("track", { Theme.playerTrackOpacity(increaseContrast: $0) }),
            ("fill", { Theme.playerFillOpacity(increaseContrast: $0) }),
            ("transport", { Theme.playerTransportOpacity(increaseContrast: $0) }),
            ("Favourite and Output", { Theme.playerSecondaryControlOpacity(increaseContrast: $0) }),
            ("stage hairline", { Theme.stageHairlineOpacity(increaseContrast: $0) }),
            ("stage artist", { Theme.stageArtistOpacity(increaseContrast: $0) }),
            ("stage track", { Theme.stageTrackOpacity(increaseContrast: $0) }),
            ("current dot", { Theme.pageDotCurrentOpacity(increaseContrast: $0) }),
            ("other dots", { Theme.pageDotOtherOpacity(hovering: false, increaseContrast: $0) }),
            ("other dots, hovered", { Theme.pageDotOtherOpacity(hovering: true, increaseContrast: $0) }),
        ]
        for (name, opacity) in tokens {
            XCTAssertGreaterThan(opacity(true), opacity(false), name)
        }
    }

    func testTheScrubbersFillStandsOnItsTrack() {
        for contrast in [false, true] {
            let track = Theme.playerTrackOpacity(increaseContrast: contrast)
            XCTAssertGreaterThanOrEqual(
                ratio(Theme.playerFillOpacity(increaseContrast: contrast), over: track), 3, "Increase Contrast \(contrast)"
            )
        }
        XCTAssertGreaterThanOrEqual(ratio(Theme.playerTrackOpacity(increaseContrast: true)), 3, "the empty track too")
    }

    func testEveryPageDotIsVisibleAndTheCurrentOneStandsOut() {
        for contrast in [false, true] {
            let current = PageDots.opacity(index: 1, current: 1, hovering: false, increaseContrast: contrast)
            let resting = PageDots.opacity(index: 0, current: 1, hovering: false, increaseContrast: contrast)
            let hovered = PageDots.opacity(index: 0, current: 1, hovering: true, increaseContrast: contrast)
            XCTAssertGreaterThanOrEqual(ratio(resting), 3, "Increase Contrast \(contrast)")
            XCTAssertGreaterThan(hovered, resting)
            XCTAssertGreaterThan(current, hovered)
        }
    }

    /// LIVE is 9 pt type: 4.5:1 on its plate, and the plate 3:1 on the island.
    func testTheLiveMarkIsReadable() throws {
        let plate = try XCTUnwrap(NSColor(Theme.liveBadgeFill).usingColorSpace(.sRGB))
        func linear(_ channel: CGFloat) -> Double {
            let value = Double(channel)
            return value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        let luminance = 0.2126 * linear(plate.redComponent) + 0.7152 * linear(plate.greenComponent)
            + 0.0722 * linear(plate.blueComponent)
        XCTAssertGreaterThanOrEqual(1.05 / (luminance + 0.05), 4.5, "white on the plate")
        XCTAssertGreaterThanOrEqual((luminance + 0.05) / 0.05, 3, "the plate on black")
    }

    /// The dots' targets reach out of their band into the page, and there they
    /// must not cover anything the page answers with.
    func testTheDotsTargetsClearEveryPagesLastControl() {
        let notch = CGSize(width: 185, height: SurfaceLayout.referenceNotchHeight)
        for width in [CGFloat(480), 560, 620] {
            func top(_ page: NotchViewModel.Surface) -> CGFloat {
                let body = SurfaceLayout.bodySize(for: page, bodyWidth: width, notch: notch)
                return PageDotsLayout.rowFrame(bodySize: body).minY - notch.height
            }
            XCTAssertGreaterThanOrEqual(top(.player), PlayerLayout().target(.playPause).maxY)
            XCTAssertGreaterThanOrEqual(top(.clipboard), ClipboardLayout.viewport(bodyWidth: width).maxY)
            XCTAssertGreaterThanOrEqual(top(.translate), TranslateLayout.resultCard(bodyWidth: width).maxY)
        }
    }

    // MARK: - The cover's light

    /// Nothing in the header row, where the camera is, and no line where the
    /// light begins: no point of depth adds more than a few hundredths of it.
    func testTheCoversLightRisesOutOfTheBlackUnderTheHeader() {
        XCTAssertEqual(CoverAmbientWash.strength(atDepth: -20), 0)
        XCTAssertEqual(CoverAmbientWash.strength(atDepth: 0), 0)
        XCTAssertEqual(CoverAmbientWash.strength(atDepth: CoverAmbientWash.riseDepth), 1)
        XCTAssertEqual(CoverAmbientWash.strength(atDepth: 400), 1)
        for depth in stride(from: CGFloat(0), to: CoverAmbientWash.riseDepth, by: 1) {
            let step = CoverAmbientWash.strength(atDepth: depth + 1) - CoverAmbientWash.strength(atDepth: depth)
            XCTAssertGreaterThan(step, 0, "at \(depth)")
            XCTAssertLessThan(step, 0.03, "at \(depth)")
        }
    }

    func testOnlyThePlayerAndTheStageCarryTheLight() {
        let lit = NotchViewModel.Surface.allCases.filter { CoverAmbientWash.cast(for: $0) != nil }
        XCTAssertEqual(lit, [.player, .stage])
    }
}
