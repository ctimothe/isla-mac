import SwiftUI
import XCTest
@testable import IslaKit

/// The glass card lit by its cover, rendered for real.
///
/// With a cover, the glass style no longer lays window vibrancy underneath —
/// the cover is the light — so ImageRenderer can photograph it, which the
/// solid-only harness could not. Set `COVER_IN` to a square image and
/// `SHOT_GLASS_OUT` to a path to keep the photograph.
@MainActor
final class LockCardCoverLightTests: XCTestCase {
    func testTheGlassCardRendersLitByItsCover() async throws {
        let defaults = UserDefaults.standard
        let hadStyle = defaults.object(forKey: NotchViewModel.lockCardStyleKey)
        defaults.set(NotchViewModel.LockCardStyle.automatic.rawValue, forKey: NotchViewModel.lockCardStyleKey)
        defer {
            if let hadStyle { defaults.set(hadStyle, forKey: NotchViewModel.lockCardStyleKey) }
            else { defaults.removeObject(forKey: NotchViewModel.lockCardStyleKey) }
        }

        let media = MediaController()
        media.isolateFromPlayers()
        var snap = NowPlayingFeed.Snapshot()
        snap.title = "Waiting Room"; snap.artist = "Phoebe Bridgers"; snap.album = "Lost Ark Studio Vol. 08"
        snap.duration = 238; snap.elapsed = 84; snap.rate = 1; snap.isPlaying = true
        snap.takenAt = Date(); snap.playerPID = 4242
        if let path = ProcessInfo.processInfo.environment["COVER_IN"],
           let data = try? Data(contentsOf: URL(fileURLWithPath: path)) {
            snap.artwork = data
        } else {
            let cover = NSImage(size: NSSize(width: 300, height: 300))
            cover.lockFocus()
            NSGradient(starting: .systemTeal, ending: .systemIndigo)?
                .draw(in: NSRect(x: 0, y: 0, width: 300, height: 300), angle: 60)
            cover.unlockFocus()
            snap.artwork = NSBitmapImageRep(data: cover.tiffRepresentation!)!
                .representation(using: .png, properties: [:])
        }
        media.apply(snap)
        for _ in 0..<80 where media.artwork == nil {
            try? await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertNotNil(media.artwork, "the fixture: a cover to light the card")

        let lyrics = LyricsStore()
        lyrics.present(.ready(LyricTimeline(
            lines: [
                .init(at: 60, text: "I get up, get dressed and get out"),
                .init(at: 70, text: "Walk the length of the block and back"),
                .init(at: 80, text: "Sit in the waiting room again"),
                .init(at: 90, text: "Wondering if it's all in my head"),
                .init(at: 100, text: "And the line that comes after that"),
            ],
            granularity: .line
        )))

        for pane in [LockScreenCard.Pane.player, .lyrics] {
            let renderer = ImageRenderer(content: LockScreenCard(media: media, lyrics: lyrics, initialPane: pane))
            renderer.scale = 1
            let image = try XCTUnwrap(renderer.nsImage, "\(pane.rawValue) must render")
            XCTAssertEqual(image.size, LockScreenCard.size)
        }

        if let out = ProcessInfo.processInfo.environment["SHOT_GLASS_OUT"] {
            let sheet = ImageRenderer(content: CoverSheet(media: media, lyrics: lyrics))
            sheet.scale = 2
            if let image = sheet.nsImage, let tiff = image.tiffRepresentation,
               let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
                try png.write(to: URL(fileURLWithPath: out))
                print("SHOT written to \(out)")
            }
        }
    }
}

extension LockCardCoverLightTests {
    /// Every glass level at every size renders at the size its window is cut
    /// to. Set `SHOT_GRID_OUT` (and `COVER_IN`) to keep a photograph of all six.
    func testEveryGlassAndSizeRendersAtItsSize() async throws {
        let defaults = UserDefaults.standard
        let hadStyle = defaults.object(forKey: NotchViewModel.lockCardStyleKey)
        let hadSize = defaults.object(forKey: NotchViewModel.lockCardSizeKey)
        defer {
            if let hadStyle { defaults.set(hadStyle, forKey: NotchViewModel.lockCardStyleKey) }
            else { defaults.removeObject(forKey: NotchViewModel.lockCardStyleKey) }
            if let hadSize { defaults.set(hadSize, forKey: NotchViewModel.lockCardSizeKey) }
            else { defaults.removeObject(forKey: NotchViewModel.lockCardSizeKey) }
        }
        let media = MediaController()
        media.isolateFromPlayers()
        var snap = NowPlayingFeed.Snapshot()
        snap.title = "Waiting Room"; snap.artist = "Phoebe Bridgers"; snap.album = "Vol. 08"
        snap.duration = 238; snap.elapsed = 84; snap.rate = 1; snap.isPlaying = true
        snap.takenAt = Date(); snap.playerPID = 4242
        if let path = ProcessInfo.processInfo.environment["COVER_IN"],
           let data = try? Data(contentsOf: URL(fileURLWithPath: path)) {
            snap.artwork = data
        } else {
            let cover = NSImage(size: NSSize(width: 300, height: 300))
            cover.lockFocus()
            NSGradient(starting: .systemOrange, ending: .systemPink)?
                .draw(in: NSRect(x: 0, y: 0, width: 300, height: 300), angle: 60)
            cover.unlockFocus()
            snap.artwork = NSBitmapImageRep(data: cover.tiffRepresentation!)!
                .representation(using: .png, properties: [:])
        }
        media.apply(snap)
        for _ in 0..<80 where media.artwork == nil {
            try? await Task.sleep(for: .milliseconds(20))
        }
        let lyrics = LyricsStore()

        var shots: [(String, NSImage)] = []
        for size in NotchViewModel.LockCardSize.allCases {
            for style in NotchViewModel.LockCardStyle.allCases {
                defaults.set(style.rawValue, forKey: NotchViewModel.lockCardStyleKey)
                defaults.set(size.rawValue, forKey: NotchViewModel.lockCardSizeKey)
                let renderer = ImageRenderer(content: LockScreenCard(media: media, lyrics: lyrics))
                renderer.scale = 2
                let image = try XCTUnwrap(renderer.nsImage, "\(style.rawValue) \(size.rawValue)")
                XCTAssertEqual(image.size, LockScreenCard.size(for: size), "\(style.rawValue) \(size.rawValue)")
                shots.append(("\(style.rawValue) \(size.rawValue)", image))
            }
        }

        if let out = ProcessInfo.processInfo.environment["SHOT_GRID_OUT"] {
            let sheet = ImageRenderer(content: GridSheet(shots: shots))
            sheet.scale = 1
            if let image = sheet.nsImage, let tiff = image.tiffRepresentation,
               let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
                try png.write(to: URL(fileURLWithPath: out))
                print("SHOT written to \(out)")
            }
        }
    }
}

extension LockCardCoverLightTests {
    /// A plain 64×64 cover, drawn in sRGB, with `whiteColumns` of its 64
    /// columns white from the left and the rest black.
    private func cover(whiteColumns: Int) -> NSImage {
        NSImage(size: NSSize(width: 64, height: 64), flipped: false) { rect in
            NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 1).setFill()
            rect.fill()
            NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1).setFill()
            NSRect(x: 0, y: 0, width: CGFloat(whiteColumns), height: 64).fill()
            return true
        }
    }

    /// The wash is scaled to how bright the cover is, so that reading has to
    /// be right at the ends: white is 1, black is 0.
    ///
    /// And a cover that is half white is measured as white, not as the 0.5 an
    /// average would give: the blur spreads the white half across the card
    /// and the type over it is the type that has to hold, so the reading is
    /// the 90th percentile — the bright end — rather than the mean.
    func testCoverLumaReadsWhiteAsOneAndBlackAsZero() {
        XCTAssertEqual(LockCardLegibility.coverLuma(of: cover(whiteColumns: 64)), 1, accuracy: 0.01)
        XCTAssertEqual(LockCardLegibility.coverLuma(of: cover(whiteColumns: 0)), 0, accuracy: 0.01)
        XCTAssertGreaterThanOrEqual(LockCardLegibility.coverLuma(of: cover(whiteColumns: 32)), 0.9)
    }

    /// A 64×64 black cover with white drawn in `rects`.
    private func cover(white rects: [NSRect]) -> NSImage {
        NSImage(size: NSSize(width: 64, height: 64), flipped: false) { rect in
            NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 1).setFill()
            rect.fill()
            NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1).setFill()
            rects.forEach { $0.fill() }
            return true
        }
    }

    /// Only what the card shows is measured. The cover is zoomed 1.5× and
    /// cropped to the card's shape, so a pale patch in the middle that is a
    /// sixteenth of the cover is a fifth of the card — the visual lab's disc,
    /// which left the times at 3.9:1 when the whole cover was measured.
    func testCoverLumaReadsThePaleMiddleTheCardShows() {
        let middle = cover(white: [NSRect(x: 24, y: 24, width: 16, height: 16)])
        XCTAssertGreaterThanOrEqual(LockCardLegibility.coverLuma(of: middle), 0.9)
    }

    /// And a pale band the zoom crops away does not darken the card: the top
    /// and bottom eighths of a square cover never reach it.
    func testCoverLumaIgnoresWhatTheCropCutsAway() {
        let bands = cover(white: [
            NSRect(x: 0, y: 0, width: 64, height: 8),
            NSRect(x: 0, y: 56, width: 64, height: 8),
        ])
        XCTAssertLessThanOrEqual(LockCardLegibility.coverLuma(of: bands), 0.1)
    }

    /// The reading is the same for the same artwork every time it is asked —
    /// the card asks on every redraw, and the cache answers.
    func testCoverLumaIsStableForOneImage() {
        let image = cover(whiteColumns: 16)
        let first = LockCardLegibility.coverLuma(of: image)
        XCTAssertEqual(LockCardLegibility.coverLuma(of: image), first)
    }
}

private struct GridSheet: View {
    let shots: [(String, NSImage)]

    var body: some View {
        ZStack {
            // A wallpaper with detail in it, so what shows through is visible.
            LinearGradient(
                colors: [Color(red: 0.30, green: 0.45, blue: 0.70), Color(red: 0.85, green: 0.55, blue: 0.40)],
                startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(spacing: 24) {
                ForEach(0..<2, id: \.self) { row in
                    HStack(spacing: 24) {
                        ForEach(0..<3, id: \.self) { column in
                            let shot = shots[row * 3 + column]
                            VStack(spacing: 6) {
                                Image(nsImage: shot.1)
                                Text(shot.0).font(.system(size: 11, weight: .semibold)).foregroundStyle(.white)
                            }
                        }
                    }
                }
            }
        }
        .frame(width: 1560, height: 760)
    }
}

private struct CoverSheet: View {
    let media: MediaController
    let lyrics: LyricsStore

    var body: some View {
        ZStack {
            // A lock-screen wallpaper's kind of light, for the photograph.
            LinearGradient(
                colors: [Color(red: 0.55, green: 0.58, blue: 0.66), Color(red: 0.36, green: 0.38, blue: 0.47)],
                startPoint: .top, endPoint: .bottom)
            HStack(spacing: 40) {
                LockScreenCard(media: media, lyrics: lyrics, initialPane: .player)
                LockScreenCard(media: media, lyrics: lyrics, initialPane: .lyrics)
            }
        }
        .frame(width: 1080, height: 400)
    }
}
