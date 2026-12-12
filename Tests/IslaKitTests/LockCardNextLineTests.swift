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

    /// The rule that picks it: the timeline's `upcoming`, or the line after it
    /// where the timeline already stands `upcoming` in the sung slot (the
    /// intro, a breath between lines, the read-ahead stretch), except where
    /// the song has no line left and where the sung line's translation takes
    /// the row.
    func testTheNextLineIsTheTimelinesUpcomingOrTheOneAfterIt() {
        let lines: [LyricsStore.Line] = zip(Self.times, Self.words).map { .init(at: $0, text: $1) }
        func next(_ moment: LyricMoment, translated: Bool = false) -> Int? {
            LockScreenCard.nextLine(
                below: moment.centre, upcoming: moment.upcoming, lineCount: lines.count, hasTranslation: translated
            )
        }

        let mid = LyricSweep.moment(in: lines, at: 25)
        XCTAssertEqual(next(mid), 3)
        XCTAssertNil(next(LyricSweep.moment(in: lines, at: 50)), "the last line has nothing after it")
        XCTAssertNil(next(mid, translated: true), "a translation takes the row")

        let intro = LyricSweep.moment(in: lines, at: 0)
        XCTAssertEqual(intro.centre, intro.upcoming, "the premise: through the intro both are the opening line")
        XCTAssertEqual(next(intro), 1, "the opening line stands sung, and the second under it")

        // The end of a line sung straight into the next: read-ahead stands the
        // next line in the sung slot before it starts. The row under it must
        // not blink out for that stretch.
        let leads = stride(from: 22.0, to: 32.0, by: 0.05).map {
            LyricSweep.readingMoment(in: lines, at: $0, readAhead: .half)
        }
        let early = leads.first { $0.current == nil && $0.centre == 3 }
        XCTAssertNotNil(early, "the premise: read-ahead stands line 3 sung before 32 s")
        if let early {
            XCTAssertEqual(early.upcoming, 3)
            XCTAssertEqual(next(early), 4, "the line after the one standing sung")
        }
        XCTAssertTrue(leads.allSatisfy { next($0) != nil }, "no blink through line 2 and its read-ahead")

        // A breath: line 2 ends at 26 and line 3 starts at 32, so from 26
        // nothing is sung and the centre is the upcoming line.
        var breathed = lines
        breathed[2].end = 26
        let breath = LyricSweep.moment(in: breathed, at: 28)
        XCTAssertNil(breath.current, "the premise: nothing is sung in the breath")
        XCTAssertEqual(breath.centre, 3)
        XCTAssertEqual(next(breath), 4, "the line after the one standing sung")
    }
}
