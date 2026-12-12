import SwiftUI
import XCTest
@testable import IslaKit

/// The expanded alerts on the three-step scale (spec §5.6; canvas boards
/// IslandHeadphones, LiveTimerControls, LiveMicrophoneControls, LiveTimerDone,
/// AlertUpdate and its Downloading, Installing and Ru siblings), drawn in the
/// shape's own height so none is cut off. Run with
/// `Scripts/visual-lab.sh <folder> VisualLabPillTests`.
extension VisualLabPillTests {
    private static var alertSize: CGSize { CGSize(width: VisualLab.windowSize.width, height: 190) }

    private func release() -> UpdateCheck.Release {
        UpdateCheck.Release(
            version: "0.5.1", page: URL(string: "https://github.com/ctimothe/isla-mac/releases/tag/v0.5.1")!,
            notes: "Lyrics hold still under a resting hand.",
            dmg: .init(name: "Isla-0.5.1.dmg", url: URL(fileURLWithPath: "/lab/Isla-0.5.1.dmg"), size: 6_200_000),
            signature: .init(name: "Isla-0.5.1.dmg.sig", url: URL(fileURLWithPath: "/lab/Isla-0.5.1.dmg.sig"), size: 88)
        )
    }

    func testSmallAndMediumAlertVariants() async throws {
        let session = try makeSession()
        let shoot = LabPhotographer(session: session, surface: "pill")
        let size = Self.alertSize
        let timer = LiveActivity.timer(IslandTimerState(kind: .countdown(duration: 300), runningSince: Date(), banked: 0))
        let microphone = LiveActivity.recording(CaptureState(microphone: ["com.apple.FaceTime"], camera: false))
        let cases: [(String, (NotchViewModel) -> Void, [LabVariant], String?)] = [
            ("alert-headphones", {
                $0.ambient = .headphones(name: "AirPods Pro", symbol: "airpodspro")
            }, [.base, .russian], "Small, 306 x 108 at 18 / 36: the glyph, \"Connected\" at 0.55 and the name."),
            ("alert-headphones-long-name", {
                $0.ambient = .headphones(name: "Beats Studio Pro Wireless Special Edition", symbol: "headphones")
            }, [.base], "The name truncates at its tail, 40 pt from the right edge."),
            ("alert-timer-done", { $0.ambient = .timerDone(duration: 300) }, [.base, .russian],
             "Small: Timer over Done at 0.55, and the length it ran."),
            ("alert-timer-controls", {
                $0.liveActivities = [timer]
                $0.expandedLive = timer.kind
            }, [.base, .russian], "Medium, 336 x 120 at 24 / 36: the timer's two round buttons."),
            ("alert-microphone-controls", {
                $0.liveActivities = [microphone]
                $0.expandedLive = microphone.kind
            }, [.base, .russian], "Medium: the microphone's Mute and Quit."),
        ]
        for (name, configure, variants, notes) in cases {
            try await shoot.shoot(name, variants: variants, size: size, notes: notes) { variant in
                Self.scene(try await self.pill(session, configure: configure), variant, height: size.height)
            }
        }
    }

    /// Update ready and the install that follows it, in place: the Large box
    /// with Install solid in the blue; the buttons replaced by a 6 pt bar and
    /// the title by the step; Russian, where the words flow.
    func testUpdateAlertStages() async throws {
        let session = try makeSession()
        addTeardownBlock { @MainActor in UpdateInstaller.sharedOverride = nil }
        let shoot = LabPhotographer(session: session, surface: "pill")
        let size = Self.alertSize
        let stages: [(String, UpdateInstaller.Phase?, [LabVariant], String)] = [
            ("alert-update-ready", nil, [.base, .light, .russian, .contrast, .w480],
             "Large, 336 x 158: Later at 0.22, Install solid in the blue with white type."),
            ("alert-update-downloading", .downloading(received: 3_100_000, total: 6_200_000), [.base, .russian],
             "After Install: the buttons give way to a 6 pt bar, the title to the step and the line to its bytes."),
            ("alert-update-verifying", .verifying, [.base], "The bar is full while the signature is checked."),
            ("alert-update-installing", .installing, [.base, .russian], "Installing…, the bar full, then Isla restarts."),
            ("alert-update-failed", .failed(.offline), [.base, .russian], "A failure: the reason under the title, Try Again in Install's place."),
        ]
        for (name, phase, variants, caption) in stages {
            try await shoot.shoot(name, variants: variants, size: size, notes: caption) { variant in
                let installer = UpdateInstaller(environment: .neverInstalls)
                if let phase { installer.presentForTests(phase, release: self.release()) }
                UpdateInstaller.sharedOverride = installer
                return Self.scene(try await self.pill(session, configure: {
                    $0.updateOffer = UpdateOffer(release: self.release())
                }), variant, height: size.height)
            }
        }
    }
}
