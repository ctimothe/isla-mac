import XCTest
@testable import IslaKit

/// What the timer and agent actions do once Shortcuts has called them.
///
/// `perform()` needs the live app, so each action's work is a static function
/// handed its collaborator, and that is what is held here. Whether Shortcuts
/// lists the actions is `Scripts/test-package.sh`'s question, and whether Siri
/// understands the phrases a person's (KB-05).
@MainActor
final class IntentActionsTests: XCTestCase {

    private func makeTimers() -> IslandTimerCenter {
        IslandTimerCenter(environment: IslandTimerCenter.Environment(
            now: { Date(timeIntervalSince1970: 1_000_000) },
            after: { _, _ in {} }
        ))
    }

    // MARK: Timer and stopwatch

    func testStartTimerCountsTheMinutesAskedFor() {
        let timers = makeTimers()
        StartTimerIntent.start(minutes: 7, on: timers)
        XCTAssertEqual(timers.countdown?.kind, .countdown(duration: 420))
        XCTAssertEqual(timers.countdown?.isPaused, false)
        StartTimerIntent.start(minutes: 1440, on: timers)
        XCTAssertEqual(
            timers.countdown?.kind, .countdown(duration: IslandTimerCenter.maxSeconds),
            "the longest length the action offers is the longest the center keeps"
        )
    }

    /// A variable from another action is not held to the parameter's range,
    /// and multiplying it as an `Int` would have trapped.
    func testAnAbsurdLengthIsClampedRatherThanTrapping() {
        let timers = makeTimers()
        StartTimerIntent.start(minutes: .max, on: timers)
        XCTAssertEqual(timers.countdown?.kind, .countdown(duration: IslandTimerCenter.maxSeconds))
        StartTimerIntent.start(minutes: -5, on: timers)
        XCTAssertEqual(timers.countdown?.kind, .countdown(duration: 1))
    }

    func testCancelTimerSaysWhenThereIsNone() throws {
        let timers = makeTimers()
        StartTimerIntent.start(minutes: 5, on: timers)
        try CancelTimerIntent.cancel(on: timers)
        XCTAssertNil(timers.countdown)
        XCTAssertThrowsError(try CancelTimerIntent.cancel(on: timers)) {
            XCTAssertEqual($0 as? IslaIntentError, .noTimer)
        }
    }

    func testStartStopwatchResumesAPausedOne() throws {
        let timers = makeTimers()
        StartStopwatchIntent.start(on: timers)
        XCTAssertEqual(timers.stopwatch?.isPaused, false)
        timers.pauseStopwatch()
        StartStopwatchIntent.start(on: timers)
        XCTAssertEqual(timers.stopwatch?.isPaused, false, "Start on a paused stopwatch did nothing")

        try ResetStopwatchIntent.reset(on: timers)
        XCTAssertNil(timers.stopwatch)
        XCTAssertThrowsError(try ResetStopwatchIntent.reset(on: timers)) {
            XCTAssertEqual($0 as? IslaIntentError, .noStopwatch)
        }
    }

    // MARK: Agent

    func testStartCarriesItsOwnIDAndFallsBackToTheSharedOne() {
        XCTAssertEqual(
            StartAgentActivityIntent.command(
                id: " build ", title: "Build", status: "Compiling", progress: 4, appBundleID: nil
            ),
            .start(
                id: "build", title: "Build", status: "Compiling", phase: .running,
                progress: 1, step: nil, total: nil, appBundleID: nil, ttl: nil
            )
        )
        XCTAssertEqual(
            StartAgentActivityIntent.command(id: "", title: nil, status: "", progress: nil, appBundleID: nil),
            .start(
                id: AgentActivityState.defaultID, title: AgentActivityState.defaultTitle, status: "",
                phase: .running, progress: nil, step: nil, total: nil, appBundleID: nil, ttl: nil
            )
        )
    }

    /// No ID means the activity on the island, not one called "default".
    func testUpdateNamesAnActivityOnlyWhenGivenAnID() {
        XCTAssertEqual(
            UpdateAgentActivityIntent.command(id: "build", status: "Approve?", phase: .needsInput, progress: nil),
            .update(
                id: "build", title: nil, status: "Approve?", phase: .needsInput,
                progress: nil, step: nil, total: nil, appBundleID: nil, ttl: nil
            )
        )
        XCTAssertEqual(
            UpdateAgentActivityIntent.command(id: nil, status: nil, phase: .done, progress: nil),
            .update(
                id: nil, title: nil, status: nil, phase: .done,
                progress: nil, step: nil, total: nil, appBundleID: nil, ttl: nil
            )
        )
    }

    /// The picker offers every phase there is, and its stored words are the
    /// ones the old text field and the URLs read the same way.
    func testThePhasePickerSpeaksTheURLsWords() {
        XCTAssertEqual(Set(AgentPhaseOption.allCases.map(\.phase)), Set(AgentActivityState.Phase.allCases))
        for option in AgentPhaseOption.allCases {
            XCTAssertEqual(AgentActivityState.Phase.parse(option.rawValue), option.phase)
            XCTAssertNotNil(AgentPhaseOption.caseDisplayRepresentations[option])
        }
    }
}
