import Foundation
import XCTest
@testable import IslaKit

/// Whether the run before this one quit, played out over launches: a copy that
/// crashed cannot say so itself, so the next one has to find out.
final class RunMarkTests: XCTestCase {
    private var suiteName = ""
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        suiteName = "RunMarkTests-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
    }

    private func at(_ seconds: TimeInterval) -> Date { Date(timeIntervalSince1970: 1_797_000_000 + seconds) }

    func testTheFirstLaunchKnowsOfNoRunBefore() {
        RunMark.began(in: defaults, version: "0.6.1", processID: 10, now: at(0))
        XCTAssertNil(RunMark.previous(in: defaults))
        XCTAssertNil(RunMark.lastUnclean(in: defaults))
    }

    func testARunThatQuitIsReportedAsQuit() {
        RunMark.began(in: defaults, version: "0.6.0", processID: 10, now: at(0))
        RunMark.endedCleanly(in: defaults, processID: 10, now: at(60))
        RunMark.began(in: defaults, version: "0.6.1", processID: 11, now: at(62))
        XCTAssertEqual(RunMark.previous(in: defaults), .init(version: "0.6.0", started: at(0), quit: at(60)))
        XCTAssertNil(RunMark.lastUnclean(in: defaults))
    }

    func testARunThatNeverQuitIsReportedAndRememberedPastACleanOne() {
        RunMark.began(in: defaults, version: "0.6.0", processID: 10, now: at(0))
        RunMark.began(in: defaults, version: "0.6.0", processID: 11, now: at(100))
        let crashed = RunMark.Ended(version: "0.6.0", started: at(0), quit: nil)
        XCTAssertEqual(RunMark.previous(in: defaults), crashed)

        RunMark.endedCleanly(in: defaults, processID: 11, now: at(200))
        RunMark.began(in: defaults, version: "0.6.1", processID: 12, now: at(201))
        XCTAssertEqual(RunMark.previous(in: defaults)?.quit, at(200))
        XCTAssertEqual(RunMark.lastUnclean(in: defaults), crashed)
    }

    /// A second copy hands over and quits through the same delegate method;
    /// it must not mark the copy still running as gone.
    func testACopyThatHandsOverDoesNotTakeOffTheRunningCopysMark() {
        RunMark.began(in: defaults, version: "0.6.0", processID: 10, now: at(0))
        RunMark.endedCleanly(in: defaults, processID: 99, now: at(5))
        RunMark.began(in: defaults, version: "0.6.0", processID: 11, now: at(100))
        XCTAssertEqual(RunMark.previous(in: defaults), .init(version: "0.6.0", started: at(0), quit: nil))
    }

    func testADamagedMarkInventsNoCrash() {
        defaults.set(Data("nonsense".utf8), forKey: RunMark.key)
        RunMark.began(in: defaults, version: "0.6.0", processID: 10, now: at(0))
        XCTAssertNil(RunMark.previous(in: defaults))
        RunMark.endedCleanly(in: defaults, processID: 10, now: at(1))
        XCTAssertEqual(RunMark.previous(in: defaults)?.quit, at(1))
    }
}
