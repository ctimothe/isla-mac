import Foundation
import XCTest
@testable import IslaKit

/// Several agent sessions at once, how each one ends, and what a caller's
/// text, counts and rate may do. The rules a script relies on are written in
/// `docs/agent-hooks.md`.
@MainActor
final class AgentSessionTests: XCTestCase {
    /// A center on a clock the test moves, with its delayed work run in order
    /// as the clock passes it.
    private final class Bench {
        var now = Date(timeIntervalSinceReferenceDate: 50_000)
        var due: [(at: Date, work: DispatchWorkItem)] = []
        var attention: [AgentActivityState] = []
        var finished: [AgentActivityState] = []
        var center: AgentActivityCenter!

        @MainActor init() {
            center = AgentActivityCenter(
                clock: { [unowned self] in self.now },
                schedule: { [unowned self] delay, action in
                    let work = DispatchWorkItem { MainActor.assumeIsolated { action() } }
                    self.due.append((self.now.addingTimeInterval(delay), work))
                    return work
                }
            )
            center.onNeedsAttention = { [unowned self] in self.attention.append($0) }
            center.onFinished = { [unowned self] in self.finished.append($0) }
        }

        func pass(_ seconds: TimeInterval) {
            let end = now.addingTimeInterval(seconds)
            while let next = due.enumerated().filter({ $0.element.at <= end })
                .min(by: { $0.element.at < $1.element.at }) {
                due.remove(at: next.offset)
                now = max(now, next.element.at)
                if !next.element.work.isCancelled { next.element.work.perform() }
            }
            now = end
        }

        @MainActor func send(_ link: String, file: StaticString = #filePath, line: UInt = #line) {
            guard let url = URL(string: "isla://agent/" + link), let command = AgentActivityCommand.parse(url) else {
                return XCTFail("not a command: \(link)", file: file, line: line)
            }
            center.apply(command)
        }

        @MainActor func session(_ id: String) -> AgentActivityState? {
            center.sessions.first { $0.id == id }
        }
    }

    // MARK: Several sessions

    func testAQuestionIsNotErasedByAnotherRunAndTheListIsInRankOrder() {
        let bench = Bench()
        bench.send("start?id=ask&title=Claude&phase=needs_input&status=Approve")
        bench.send("start?id=a&title=A")
        bench.send("start?id=b&title=B")
        bench.send("fail?id=broken&title=Tests")
        bench.send("finish?id=ok&title=Lint")
        XCTAssertEqual(bench.center.sessions.map(\.id), ["ask", "broken", "b", "a", "ok"])

        // Progress does not make two runs trade places.
        bench.send("update?id=a&status=Linking")
        XCTAssertEqual(bench.center.sessions.map(\.id), ["ask", "broken", "b", "a", "ok"])
        XCTAssertEqual(bench.center.current?.id, "ask")

        bench.center.dismiss()
        XCTAssertEqual(bench.center.current?.id, "broken", "the next one surfaces")
        bench.center.dismiss(id: "b")
        XCTAssertEqual(bench.center.sessions.map(\.id), ["broken", "a", "ok"])
        bench.center.dismissAll()
        XCTAssertNil(bench.center.current)
        XCTAssertTrue(bench.center.sessions.isEmpty)
    }

    func testOneJobEndingDoesNotMarkAnotherSucceeded() {
        let bench = Bench()
        bench.send("start?id=a&title=Job%20A")
        bench.send("start?id=b&title=Job%20B")
        bench.send("finish?id=a&status=Succeeded")
        XCTAssertEqual(bench.session("a")?.phase, .done)
        XCTAssertEqual(bench.session("a")?.title, "Job A")
        XCTAssertEqual(bench.session("b")?.phase, .running)
        XCTAssertEqual(bench.finished.map(\.id), ["a"])
    }

    func testCommandsWithoutAnIDTakeTheOnlySession() {
        let bench = Bench()
        bench.send("start?id=build1&title=Build")
        bench.send("update?status=Linking")
        XCTAssertEqual(bench.session("build1")?.status, "Linking")
        bench.send("fail?status=Exit%201")
        XCTAssertEqual(bench.session("build1")?.phase, .failed)
        XCTAssertEqual(bench.center.sessions.count, 1)
        bench.send("end")
        XCTAssertNil(bench.center.current)
    }

    func testCommandsWithoutAnIDNeverTouchAnUnrelatedSession() {
        let bench = Bench()
        bench.send("start?id=a&title=A")
        bench.send("start?id=b&title=B")
        bench.send("end")
        XCTAssertEqual(bench.center.sessions.map(\.id), ["b", "a"], "nothing to end by default")

        bench.send("finish?status=Succeeded")
        XCTAssertEqual(bench.session("a")?.phase, .running)
        XCTAssertEqual(bench.session("b")?.phase, .running)
        XCTAssertEqual(bench.session(AgentActivityState.defaultID)?.phase, .done, "it answers for the default run")

        // The default session takes them even beside another.
        bench.center.dismissAll()
        bench.send("start?title=Mine")
        bench.send("start?id=a&title=A")
        bench.send("fail?status=Exit%201")
        XCTAssertEqual(bench.session(AgentActivityState.defaultID)?.phase, .failed)
        XCTAssertEqual(bench.session("a")?.phase, .running)
    }

    func testSessionsAreBoundedAndAQuestionOutlivesProgress() {
        let bench = Bench()
        bench.send("start?id=ask&phase=needs_input&status=Approve")
        for index in 0..<50 { bench.send("start?id=run\(index)&title=Run\(index)") }
        XCTAssertEqual(bench.center.sessions.count, AgentActivityCenter.maxSessions)
        XCTAssertEqual(bench.center.current?.id, "ask")
        XCTAssertEqual(bench.center.sessions.last?.id, "run43", "the oldest runs went")

        bench.send("finish?id=run42&status=Succeeded")
        XCTAssertNil(bench.session("run42"), "a result is the least urgent of a full list")
        XCTAssertTrue(bench.finished.isEmpty)
        bench.send("fail?id=run41")
        XCTAssertEqual(bench.session("run41")?.title, "Run41", "one that was pushed out keeps its name")
    }

    // MARK: How a session ends

    func testALongRunSaysItWentQuietAndComesBackUnderItsOwnName() {
        let bench = Bench()
        bench.send("start?id=build&title=Build&status=Compiling&step=2&total=5&app=com.apple.Terminal")
        bench.pass(AgentActivityCenter.defaultRunningTTL - 1)
        XCTAssertEqual(bench.center.current?.status, "Compiling")
        bench.pass(1)
        XCTAssertEqual(bench.center.current?.phase, .running)
        XCTAssertEqual(
            bench.center.current?.status, AgentActivityCenter.silenceNotice(AgentActivityCenter.defaultRunningTTL)
        )

        // News puts its own words back.
        bench.send("update?id=build&step=3")
        XCTAssertEqual(bench.center.current?.status, "Compiling")
        XCTAssertEqual(bench.center.current?.stepBadge, "3/5")

        bench.pass(AgentActivityCenter.defaultRunningTTL + AgentActivityCenter.silenceHold)
        XCTAssertNil(bench.center.current)
        bench.send("finish?id=build&status=Succeeded")
        XCTAssertEqual(bench.center.current?.title, "Build")
        XCTAssertEqual(bench.center.current?.appBundleID, "com.apple.Terminal")
        XCTAssertEqual(bench.finished.map(\.title), ["Build"])
    }

    func testTheTTLOfAStartOutlivesUpdatesThatDoNotRepeatIt() {
        let bench = Bench()
        bench.send("start?id=build&title=Build&status=Compiling&ttl=14400")
        bench.pass(3_000)
        bench.send("update?id=build&status=Linking")
        bench.pass(14_000)
        XCTAssertEqual(bench.center.current?.status, "Linking")

        bench.center.dismissAll()
        bench.send("start?id=forever&ttl=99999999")
        XCTAssertEqual(
            bench.center.current?.expiresAt, bench.now.addingTimeInterval(AgentActivityCenter.maxTTL)
        )
    }

    func testAShortTTLEndsWithoutANotice() {
        let bench = Bench()
        bench.send("start?title=Deployed&ttl=5")
        bench.pass(5)
        XCTAssertNil(bench.center.current)
    }

    func testAQuestionAndAFailureStand() {
        let bench = Bench()
        bench.send("start?id=ask&title=Claude&status=Running")
        bench.send("update?id=ask&phase=needs_input&status=Approve")
        bench.send("fail?id=tests&title=Tests&status=Exit%201")
        bench.pass(6 * 60 * 60)
        XCTAssertEqual(bench.center.sessions.map(\.id), ["ask", "tests"])
        bench.pass(AgentActivityCenter.needsInputTTL)
        XCTAssertEqual(bench.center.sessions.map(\.id), ["tests"], "a script that died asking goes after a day")
        bench.center.dismiss()
        XCTAssertNil(bench.center.current)
    }

    func testAResultGoesAfterItsHold() {
        let bench = Bench()
        bench.send("start?id=a&title=A")
        bench.send("finish?id=a")
        bench.pass(AgentActivityCenter.doneHold)
        XCTAssertNil(bench.center.current)
        XCTAssertEqual(bench.finished.count, 1)
    }

    func testADismissedRunReturnsForNewsOnly() {
        let bench = Bench()
        bench.send("start?id=a&title=Build&status=Compiling")
        bench.center.dismiss()
        bench.send("update?id=a&status=Linking")
        XCTAssertNil(bench.center.current, "the person put it away")
        bench.send("update?id=a&phase=needs_input&status=Approve")
        XCTAssertEqual(bench.center.current?.title, "Build")
        bench.center.dismiss()
        bench.send("update?id=a&phase=needs_input&status=Approve")
        XCTAssertNil(bench.center.current, "the same question again is not news")
        bench.send("start?id=a&title=Build")
        XCTAssertEqual(bench.center.current?.phase, .running, "a new run is")
    }

    func testWorkResumedAfterAResultStartsItsCountAgain() {
        let bench = Bench()
        bench.send("start?id=a&title=Claude&step=2&total=5")
        bench.send("finish?id=a&status=Passed")
        bench.send("update?id=a&phase=running")
        XCTAssertEqual(bench.center.current?.title, "Claude")
        XCTAssertEqual(bench.center.current?.status, "")
        XCTAssertNil(bench.center.current?.effectiveProgress)
    }

    // MARK: Cues

    func testASecondSessionAskingIsRaisedToo() {
        let bench = Bench()
        bench.send("start?id=a&phase=needs_input&status=One")
        bench.send("start?id=b&phase=needs_input&status=Two")
        bench.send("update?id=b&progress=0.5")
        XCTAssertEqual(bench.attention.map(\.id), ["a", "b"])
        XCTAssertEqual(bench.center.current?.id, "b", "the newest question is on the island")
    }

    func testALoopOfQuestionsIsHeldToAFewCuesAndTheLastIsOwed() {
        let bench = Bench()
        for index in 0..<100 { bench.send("update?id=loop&phase=needs_input&status=Question\(index)") }
        XCTAssertEqual(bench.attention.count, AgentActivityCenter.maxCues)
        XCTAssertEqual(bench.center.current?.status, "Question99")
        bench.pass(AgentActivityCenter.cueWindow)
        XCTAssertEqual(bench.attention.count, AgentActivityCenter.maxCues + 1)
        XCTAssertEqual(bench.attention.last?.status, "Question99")
        bench.pass(AgentActivityCenter.cueWindow * 3)
        XCTAssertEqual(bench.attention.count, AgentActivityCenter.maxCues + 1)
    }

    // MARK: What a caller may send

    func testTextLosesControlAndDirectionCharacters() {
        XCTAssertEqual(
            AgentActivityState.sanitize("  Build\u{0007}\n\tdone \u{202E}txt.exe\u{202C}\u{200B}\u{2066}! ", limit: 60),
            "Build done txt.exe!"
        )
        XCTAssertNil(AgentActivityState.sanitize("\u{202E}\u{200B}\n", limit: 60))
        XCTAssertEqual(AgentActivityState.sanitize("Готово ✅", limit: 60), "Готово ✅")
        XCTAssertEqual(AgentActivityState.sanitize(String(repeating: "a", count: 500), limit: 60)?.count, 60)
        let stacked = "a" + String(repeating: "\u{0301}", count: 100_000)
        XCTAssertLessThanOrEqual(AgentActivityState.sanitize(stacked, limit: 60)?.unicodeScalars.count ?? 0, 480)
    }

    func testCountsAndFractionsAreBounded() {
        let bench = Bench()
        bench.send("start?id=big&step=2000&total=8000")
        XCTAssertNil(bench.center.current?.stepBadge)
        XCTAssertEqual(bench.center.current?.effectiveProgress ?? -1, 0.25, accuracy: 1e-9)
        bench.send("start?id=odd&progress=nan&step=999&total=999")
        XCTAssertNil(bench.session("odd")?.progress)
        XCTAssertEqual(bench.session("odd")?.stepBadge, "999/999")
    }
}
