import XCTest
@testable import IslaKit

/// Tactile press-swell, causal Force Touch latch detents, and click-collapse spring routing.
@MainActor
final class TactileFeelTests: XCTestCase {
    private func scroll(
        down: CGFloat = 0, _ phase: ScrollSample.Phase = .changed, at time: TimeInterval = 0
    ) -> PageScroll {
        PageScroll(
            deltaX: 0, deltaY: down, phase: phase, momentumPhase: .none,
            precise: true, time: time, invertedFromDevice: true
        )
    }

    func testPressSwellAppliesOnlyWhileShutPressedAndMotionEnabled() {
        let swell = NotchContentView.pressSwell(isOpen: false, isPressed: true, reduceMotion: false)
        XCTAssertEqual(swell.width, NotchMetrics.pressSwellWidth)
        XCTAssertEqual(swell.height, NotchMetrics.pressSwellDepth)
        XCTAssertEqual(NotchContentView.pressSwell(isOpen: true, isPressed: true, reduceMotion: false), .zero)
        XCTAssertEqual(NotchContentView.pressSwell(isOpen: false, isPressed: false, reduceMotion: false), .zero)
        XCTAssertEqual(NotchContentView.pressSwell(isOpen: false, isPressed: true, reduceMotion: true), .zero)
    }

    func testPullLatchFiresOnceAtCommitDistanceWithHysteresisAndNeverOverLock() {
        let shut = IslandPull.Context(isOpen: false, region: .island)
        var pull = IslandPull()
        _ = pull.handle(scroll(.began, at: 0), shut)
        XCTAssertFalse(pull.latched)

        // Move past lock (10) but below commit (32): still not latched.
        _ = pull.handle(scroll(down: 20, at: 0.01), shut)
        XCTAssertEqual(pull.stage, .pulling)
        XCTAssertFalse(pull.latched)

        // Cross commitDistance (32): latches.
        _ = pull.handle(scroll(down: 15, at: 0.02), shut)
        XCTAssertTrue(pull.latched)

        // Slight pullback inside hysteresis band (progress = 25 > 19.2): stays latched.
        _ = pull.handle(scroll(down: -10, at: 0.03), shut)
        XCTAssertTrue(pull.latched)

        // Pull back past hysteresis release (progress = 15 < 19.2): unlatches.
        _ = pull.handle(scroll(down: -10, at: 0.04), shut)
        XCTAssertFalse(pull.latched)

        // Over the lock screen, a refused pull never latches.
        let locked = IslandPull.Context(isOpen: false, locked: true, region: .island)
        var lockedPull = IslandPull()
        _ = lockedPull.handle(scroll(.began, at: 0), locked)
        _ = lockedPull.handle(scroll(down: 50, at: 0.01), locked)
        XCTAssertFalse(lockedPull.latched)
    }

    func testPageTravelFiresBoundaryDetentOncePerEdgeTouch() {
        let travel = PageTravel()
        var detents = 0
        travel.onBoundaryDetent = { detents += 1 }
        let strip = PageStrip(pages: NotchViewModel.Surface.pages, widths: [400, 560, 560, 560])

        travel.grab(strip: strip, position: 0, reach: 0...1)
        travel.move(to: -0.02)
        XCTAssertEqual(detents, 0, "micro-jitter stays silent")

        travel.move(to: -0.08)
        XCTAssertEqual(detents, 1, "pushing past first page triggers once")
        travel.move(to: -0.15)
        XCTAssertEqual(detents, 1, "continuing deeper does not buzz")

        // Return inside bounds and push again: fires a fresh detent.
        travel.move(to: 0.1)
        travel.move(to: -0.06)
        XCTAssertEqual(detents, 2)

        // Upper boundary past last page.
        travel.grab(strip: strip, position: 3, reach: 2...3)
        travel.move(to: 3.1)
        XCTAssertEqual(detents, 3)
    }

    func testClickCollapseUsesCollapseSpringWhileTimedAlertsKeepAlertCollapse() {
        let clickCollapse = IslandMotion.animation(
            from: .expanded("timer"), to: .compact("timer"), wasAlert: false, reduceMotion: false
        )
        let alertCollapse = IslandMotion.animation(
            from: .expanded("headphones"), to: .compact("music"), wasAlert: true, reduceMotion: false
        )
        XCTAssertEqual(
            String(describing: clickCollapse),
            String(describing: IslandMotion.animation(for: .collapse, reduceMotion: false))
        )
        XCTAssertEqual(
            String(describing: alertCollapse),
            String(describing: IslandMotion.animation(for: .alertCollapse, reduceMotion: false))
        )
    }
}
