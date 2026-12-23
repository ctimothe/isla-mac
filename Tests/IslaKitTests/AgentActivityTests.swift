import SwiftUI
import XCTest
@testable import IslaKit

/// The agent live activity: URL parsing, step/progress calculation, the
/// needs-attention trigger, its rank beside music and the timer, and the
/// phase tint. Several sessions, expiry and hostile text are in
/// `AgentSessionTests`.
@MainActor
final class AgentActivityTests: XCTestCase {
    func testParsesStartUpdateFinishFailAndEndURLs() throws {
        let startURL = try XCTUnwrap(URL(string: "isla://agent/start?title=Claude%20Code&status=Running%20tests&step=2&total=5&app=com.apple.Terminal&id=build1"))
        XCTAssertEqual(
            AgentActivityCommand.parse(startURL),
            .start(
                id: "build1", title: "Claude Code", status: "Running tests", phase: .running,
                progress: nil, step: 2, total: 5, appBundleID: "com.apple.Terminal", ttl: nil
            )
        )

        let updateURL = try XCTUnwrap(URL(string: "isla://agent?action=update&phase=needs_input&status=Approve%20plan&progress=0.75"))
        XCTAssertEqual(
            AgentActivityCommand.parse(updateURL),
            .update(
                id: nil, title: nil, status: "Approve plan", phase: .needsInput,
                progress: 0.75, step: nil, total: nil, appBundleID: nil, ttl: nil
            )
        )

        let finishURL = try XCTUnwrap(URL(string: "isla://agent/finish?status=Green"))
        XCTAssertEqual(
            AgentActivityCommand.parse(finishURL),
            .finish(id: nil, title: nil, status: "Green", appBundleID: nil)
        )

        let failURL = try XCTUnwrap(URL(string: "isla://agent/fail?status=2%20errors"))
        XCTAssertEqual(
            AgentActivityCommand.parse(failURL),
            .fail(id: nil, title: nil, status: "2 errors", appBundleID: nil)
        )

        let endURL = try XCTUnwrap(URL(string: "isla://agent/end?id=build1"))
        XCTAssertEqual(AgentActivityCommand.parse(endURL), .end(id: "build1"))

        // Non-agent URLs (e.g. Spotify OAuth callback) are ignored.
        let spotifyURL = try XCTUnwrap(URL(string: "isla://spotify-callback?code=abc"))
        XCTAssertNil(AgentActivityCommand.parse(spotifyURL))
    }

    func testCenterLifecycleProgressAttentionAndAutoExpiry() {
        var now = Date(timeIntervalSinceReferenceDate: 10_000)
        var scheduled: [(delay: TimeInterval, work: DispatchWorkItem)] = []
        var attentions: [AgentActivityState] = []

        let center = AgentActivityCenter(
            clock: { now },
            schedule: { delay, action in
                let work = DispatchWorkItem { MainActor.assumeIsolated { action() } }
                scheduled.append((delay, work))
                return work
            }
        )
        center.onNeedsAttention = { attentions.append($0) }

        center.apply(.start(
            id: "s1", title: "Claude Code", status: "Editing", phase: .running,
            progress: nil, step: 2, total: 5, appBundleID: "com.apple.Terminal", ttl: nil
        ))
        XCTAssertEqual(center.current?.title, "Claude Code")
        XCTAssertEqual(center.current?.stepBadge, "2/5")
        XCTAssertEqual(center.current?.effectiveProgress ?? -1, 0.4, accuracy: 1e-9)
        XCTAssertTrue(attentions.isEmpty, "starting in .running does not demand attention")

        // Transitioning to needsInput fires attention once.
        now = now.addingTimeInterval(5)
        center.apply(.update(
            id: "s1", title: nil, status: "Approve?", phase: .needsInput,
            progress: nil, step: nil, total: nil, appBundleID: nil, ttl: nil
        ))
        XCTAssertEqual(attentions.count, 1)
        XCTAssertEqual(attentions.first?.phase, .needsInput)

        // A second question is raised again: it used to pass in silence,
        // because only a change of phase counted.
        now = now.addingTimeInterval(2)
        center.apply(.update(
            id: "s1", title: nil, status: "Still waiting", phase: .needsInput,
            progress: nil, step: nil, total: nil, appBundleID: nil, ttl: nil
        ))
        XCTAssertEqual(attentions.map(\.status), ["Approve?", "Still waiting"])

        // Finishing sets done with short hold and expires when the timer runs.
        now = now.addingTimeInterval(3)
        center.apply(.finish(id: "s1", title: nil, status: "All passed", appBundleID: nil))
        XCTAssertEqual(center.current?.phase, .done)
        XCTAssertEqual(center.current?.effectiveProgress, 1)
        XCTAssertEqual(scheduled.last?.delay, AgentActivityCenter.doneHold)
        scheduled.last?.work.perform()
        XCTAssertNil(center.current, "done activity auto-dismisses after hold")
    }

    func testRunningAgentWaitsUnderMusicAndTheMicrophoneAndNeedsInputOutranksTimer() {
        let now = Date(timeIntervalSinceReferenceDate: 1_000)
        let timer = LiveActivity.timer(IslandTimerState(kind: .countdown(duration: 300), runningSince: now, banked: 0))
        let running = AgentActivityState(
            id: "1", title: "Build", status: "Compiling", phase: .running,
            progress: 0.5, step: nil, total: nil, appBundleID: nil,
            updatedAt: now, expiresAt: now.addingTimeInterval(600)
        )
        let waiting = AgentActivityState(
            id: "1", title: "Claude", status: "Approve?", phase: .needsInput,
            progress: nil, step: nil, total: nil, appBundleID: nil,
            updatedAt: now, expiresAt: now.addingTimeInterval(600)
        )

        // The song keeps the island, and the run waits beside it.
        let island = IslandActivity.current(
            hud: nil, ambient: nil, isPeeking: false, musicIsVisible: true, shelfCount: 0, live: [.agent(running)]
        )
        XCTAssertEqual(island, .music)
        XCTAssertEqual(
            IslandActivity.bubbleActivity(
                beside: island, musicIsVisible: true, shelfCount: 0, live: [.agent(running)],
                isOpen: false, isLocked: false
            ),
            .live(.agent(running))
        )

        // A microphone in use has the bubble before a run that only reports
        // progress: a muted call went out of sight behind a build.
        let microphone = CaptureState(microphone: ["com.apple.FaceTime"], camera: false, muted: true)
        let both = LiveActivity.standing(
            capture: microphone, countdown: nil, stopwatch: nil, downloads: [], agent: running
        )
        XCTAssertEqual(
            IslandActivity.bubbleActivity(
                beside: .music, musicIsVisible: true, shelfCount: 0, live: both, isOpen: false, isLocked: false
            ),
            .live(.recording(microphone))
        )

        // NeedsInput agent outranks even an active countdown timer.
        let urgent = LiveActivity.standing(
            capture: nil, countdown: IslandTimerState(kind: .countdown(duration: 300), runningSince: now, banked: 0),
            stopwatch: nil, downloads: [], agent: waiting
        )
        XCTAssertEqual(urgent.first, .agent(waiting))
        XCTAssertEqual(urgent.last, timer)
    }

    func testAgentStrokeTintsByPhaseAndAllGlyphsResolve() {
        let now = Date()
        for phase in AgentActivityState.Phase.allCases {
            let state = AgentActivityState(
                id: "1", title: "Agent", status: "Status", phase: phase,
                progress: nil, step: nil, total: nil, appBundleID: nil,
                updatedAt: now, expiresAt: now.addingTimeInterval(60)
            )
            let live = LiveActivity.agent(state)
            XCTAssertTrue(live.hasControls)
            XCTAssertEqual(
                IslandStroke.tint(for: .live(live), isOpen: false),
                LiveActivityLayout.agentTint(for: phase),
                "\(phase)"
            )
            XCTAssertNil(IslandStroke.tint(for: .live(live), isOpen: true), "open panel stays neutral")
            XCTAssertNotNil(IslandGlyph(rawValue: LiveGlyph.symbol(for: live)), "glyph resolves for \(phase)")
        }
    }
}
