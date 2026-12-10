import SwiftUI
import XCTest
@testable import IslaKit

/// The standard lock card shows the line after the sung one under it (design
/// target, 2026-12-10, board `LockCard`: "the sung line and the next one").
///
/// The decision is the timeline's, not the card's: `LyricMoment.upcoming` is
/// what `LyricSweep` says the voice reaches next, so these tests drive the
/// card at positions in a song and read what it draws, rather than counting
/// lines themselves. Nothing reaches a real player or the owner's defaults.
@MainActor
final class LockCardNextLineTests: XCTestCase {
    private static let words = [
        "The line the song already passed",
        "The line just before this one",
        "The line being sung right now",
        "The line that comes next",
        "And the one after that",
    ]
    private static let times: [TimeInterval] = [2, 12, 22, 32, 42]

    private func card(
        elapsed: TimeInterval, size: NotchViewModel.LockCardSize, _ isolated: ProbeStores
    ) async -> some View {
        isolated.suite.set(size.rawValue, forKey: NotchViewModel.lockCardSizeKey)
        isolated.stores.lyrics.present(.ready(LyricTimeline(
            lines: zip(Self.times, Self.words).map { .init(at: $0, text: $1) }, granularity: .line
        )))
        await LabFixtures.play(LabFixtures.Track(elapsed: elapsed), on: isolated.stores.media)
        return LockScreenCard(media: isolated.stores.media, lyrics: isolated.stores.lyrics, initialPane: .player)
            .defaultAppStorage(isolated.suite)
    }

    private func onScreen(_ text: String, in root: AXNode) -> Bool {
        !root.all(where: { $0.label == text || $0.value == text || $0.title == text }).isEmpty
    }

    /// Mid-song the card names the sung line and, under it, the next one.
    func testTheStandardCardShowsTheNextLineUnderTheSungOne() async {
        let isolated = ProbeFixtures.isolatedStores()
        defer { isolated.release() }
        let root = await AXProbe.tree(
            of: await card(elapsed: 25, size: .standard, isolated), size: LockScreenCard.size(for: .standard)
        )
        XCTAssertTrue(onScreen(Self.words[2], in: root), "the sung line\n\(root.dump)")
        XCTAssertTrue(onScreen(Self.words[3], in: root), "the line after it\n\(root.dump)")
        XCTAssertFalse(onScreen(Self.words[4], in: root), "and no more than one\n\(root.dump)")
        XCTAssertFalse(onScreen(Self.words[1], in: root) || onScreen(Self.words[0], in: root), "nothing from before\n\(root.dump)")
    }

    /// The compact card is the standard one without its lyric: no sung line,
    /// so no next one either.
    func testTheCompactCardShowsNoLyricAtAll() async {
        let isolated = ProbeFixtures.isolatedStores()
        defer { isolated.release() }
        let root = await AXProbe.tree(
            of: await card(elapsed: 25, size: .compact, isolated), size: LockScreenCard.size(for: .compact)
        )
        for word in Self.words {
            XCTAssertFalse(onScreen(word, in: root), "\(word)\n\(root.dump)")
        }
    }

    /// The rule that picks it: the timeline's `upcoming`, except where showing
    /// it would print a line twice (the intro, when the opening line is already
    /// the sung slot), where the song has no line left, and where the sung
    /// line's translation takes the row.
    func testTheNextLineIsTheTimelinesUpcomingWithThreeExceptions() {
        let lines: [LyricsStore.Line] = zip(Self.times, Self.words).map { .init(at: $0, text: $1) }
        func upcoming(at position: TimeInterval) -> (centre: Int, upcoming: Int?) {
            let moment = LyricSweep.moment(in: lines, at: position)
            return (moment.centre, moment.upcoming)
        }

        let mid = upcoming(at: 25)
        XCTAssertEqual(
            LockScreenCard.nextLine(below: mid.centre, upcoming: mid.upcoming, hasTranslation: false), 3
        )
        let last = upcoming(at: 50)
        XCTAssertNil(
            LockScreenCard.nextLine(below: last.centre, upcoming: last.upcoming, hasTranslation: false),
            "the last line has nothing after it"
        )
        let intro = upcoming(at: 0)
        XCTAssertEqual(intro.centre, intro.upcoming, "the premise: through the intro both are the opening line")
        XCTAssertNil(
            LockScreenCard.nextLine(below: intro.centre, upcoming: intro.upcoming, hasTranslation: false),
            "the opening line is not printed twice"
        )
        XCTAssertNil(
            LockScreenCard.nextLine(below: mid.centre, upcoming: mid.upcoming, hasTranslation: true),
            "a translation takes the row"
        )
    }
}
