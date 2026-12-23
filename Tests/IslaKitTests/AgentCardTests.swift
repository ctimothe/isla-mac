import AppKit
import XCTest
@testable import IslaKit

/// The Agent card has room for what it asks, and says its phase without
/// colour (review of 2026-12-23: the words had 77 pt, and needs input and
/// failed differed only in amber against red).
@MainActor
final class AgentCardTests: XCTestCase {
    private let notch = CGSize(width: 200, height: 32)

    private func agent(
        _ phase: AgentActivityState.Phase, status: String = "Approve migration?", app: String? = nil,
        step: Int? = nil, total: Int? = nil
    ) -> AgentActivityState {
        let now = Date(timeIntervalSinceReferenceDate: 1_000)
        return AgentActivityState(
            id: "1", title: "Claude Code", status: status, phase: phase, progress: nil, step: step, total: total,
            appBundleID: app, updatedAt: now, expiresAt: now.addingTimeInterval(60)
        )
    }

    private func body(_ state: AgentActivityState, notch: CGSize? = nil) -> CGSize {
        LiveActivityLayout.bodySize(.agent(state), expanded: true, notchSize: notch ?? self.notch, bodyWidth: 560)
    }

    private func width(_ text: String, size: CGFloat, weight: NSFont.Weight = .medium) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: weight)]).width
    }

    func testARequestAndAFailureTakeTheLargeShape() {
        for phase in [AgentActivityState.Phase.needsInput, .failed] {
            for app in [nil, "com.apple.Terminal"] {
                XCTAssertEqual(
                    body(agent(phase, app: app)),
                    ExpandedAlertShape.update.bodySize(notchSize: notch, bodyWidth: 560), "\(phase)"
                )
            }
        }
        XCTAssertEqual(
            body(agent(.running)), LiveActivityLayout.controlsShape.bodySize(notchSize: notch, bodyWidth: 560),
            "nothing to press but Dismiss: the other live controls' size"
        )
    }

    /// The outline's radii are read with no notion of which card is up, so
    /// every card's shape must have the ones that are drawn and clicked.
    func testEveryCardHasTheRadiiTheOutlineAndTheHitRectsUse() {
        for phase in AgentActivityState.Phase.allCases {
            for app in [nil, "com.apple.Terminal"] {
                let state = agent(phase, app: app)
                let shape = LiveActivityLayout.cardShape(for: .agent(state))
                let radii = IslandShapeRadii.closed(for: .live(.agent(state)), liveControls: true)
                XCTAssertEqual(radii.top, shape.topRadius, "\(phase)")
                XCTAssertEqual(radii.bottom, shape.bottomRadius, "\(phase)")
            }
        }
    }

    func testTheContentFitsUnderTheCameraInEveryPhase() {
        for phase in AgentActivityState.Phase.allCases {
            for app in [nil, "com.apple.Terminal"] {
                for step in [nil, 2] {
                    let state = agent(phase, app: app, step: step, total: step.map { _ in 5 })
                    XCTAssertLessThanOrEqual(
                        AgentCardLayout.contentHeight(state), AgentCardLayout.shape(for: state).depth, "\(phase)"
                    )
                }
            }
        }
    }

    func testTheQuestionFitsOnOneLineInBothLanguages() {
        for notchWidth in [CGFloat(160), 200, 240] {
            let state = agent(.needsInput, app: "com.apple.Terminal")
            let room = AgentCardLayout.statusWidth(
                islandWidth: body(state, notch: CGSize(width: notchWidth, height: 32)).width, state: state
            )
            for words in ["Approve migration?", "Needs input", "Нужен ответ"] {
                XCTAssertLessThan(width(words, size: AgentCardLayout.statusSize), room, words)
            }
        }
    }

    func testThePhaseIsWrittenExactlyOnce() {
        for phase in AgentActivityState.Phase.allCases {
            let word = AgentCardLayout.phaseWord(phase)
            XCTAssertFalse(word.isEmpty)
            XCTAssertTrue(AgentCardLayout.showsPhaseWord(agent(phase)), "\(phase): the status does not replace it")
            let silent = agent(phase, status: "")
            XCTAssertEqual(AgentCardLayout.statusText(silent), word)
            XCTAssertFalse(AgentCardLayout.showsPhaseWord(silent), "\(phase): not twice")
        }
    }

    func testEveryPhaseHasItsOwnGlyphAndNoneIsTheChargers() {
        let symbols = AgentActivityState.Phase.allCases.map { LiveGlyph.symbol(for: .agent(agent($0))) }
        XCTAssertEqual(Set(symbols).count, symbols.count)
        XCTAssertFalse(symbols.contains(IslandGlyph.bolt.rawValue))
    }

    func testWaitingIsNotTheTimersColour() {
        XCTAssertNotEqual(LiveActivityLayout.agentTint(for: .needsInput), LiveActivityLayout.timerOrange)
    }
}

/// The card's drawings. Run with `Scripts/visual-lab.sh <folder> VisualLabPillTests`.
extension VisualLabPillTests {
    func testAgentCards() async throws {
        let session = try makeSession()
        let shoot = LabPhotographer(session: session, surface: "pill")
        let size = CGSize(width: VisualLab.windowSize.width, height: 190)
        let long = "Approve migration? It drops the sessions table and rebuilds two indexes on production before the deploy goes on."
        func agent(
            _ phase: AgentActivityState.Phase, _ status: String, app: String? = "com.apple.finder", step: Int? = nil
        ) -> LiveActivity {
            .agent(AgentActivityState(
                id: "1", title: "Claude Code", status: status, phase: phase, progress: nil,
                step: step, total: step.map { _ in 5 }, appBundleID: app,
                updatedAt: Date(), expiresAt: Date().addingTimeInterval(600)
            ))
        }
        let cases: [(String, LiveActivity, Bool, String)] = [
            ("agent-needs-input", agent(.needsInput, "Approve migration?"), true,
             "Large: the question whole, the phase in words, one labelled button and a small Dismiss."),
            ("agent-needs-input-long", agent(.needsInput, long), true, "Two lines, then the tail is cut."),
            ("agent-needs-input-bare", agent(.needsInput, "", app: nil), true, "No app, no words: Dismiss is the button."),
            ("agent-failed", agent(.failed, "2 tests failed"), true, "Its own glyph and word, not only red."),
            ("agent-running", agent(.running, "Running tests", step: 2), true, "Large for its button; the bar under the title."),
            ("agent-running-bare", agent(.running, long, app: nil, step: 2), true, "Medium: bar and two lines, no button."),
            ("agent-compact-running", agent(.running, "Running tests", step: 2), false, "The app's icon and the steps."),
            ("agent-compact-needs-input", agent(.needsInput, "Approve?"), false, "The app's icon and the request's glyph."),
        ]
        for (name, live, card, notes) in cases {
            try await shoot.shoot(name, variants: [.base, .russian], size: size, notes: notes) { variant in
                Self.scene(try await self.pill(session, configure: {
                    $0.liveActivities = [live]
                    $0.expandedLive = card ? live.kind : nil
                }), variant, height: size.height)
            }
        }
    }
}
