import Foundation
import SwiftUI

extension ExpandedAlertShape {
    /// Battery Low on the Medium step of the three-step scale, 336 × 120 at
    /// radii 24 / 36 (spec §5.6; design canvas, 2026-12-10): the Russian line
    /// runs to three lines beside the pill. It was 325.4 × 113 at 22 / 40.
    static let batteryLow = ExpandedAlertShape(
        reference: CGSize(width: 336, height: 120), topRadius: 24, bottomRadius: 36
    )
    /// Full Battery (and Timer Done, which takes its shape) on the Small step,
    /// 306 × 108 at 18 / 36. It was 305.5 × 108.
    static let batteryFull = ExpandedAlertShape(
        reference: CGSize(width: 306, height: 108), topRadius: 18, bottomRadius: 36
    )
}

/// Where Battery Low's and Full Battery's parts sit (spec §5.6), from the
/// design canvas's boards (`b_more.py`, 2026-12-10), in the reference's
/// shape-relative numbers. One table for both: the same layout on two shapes.
struct BatteryAlertLayout: Equatable {
    let shape: ExpandedAlertShape
    /// The text's left edge and the title's top, on the reference. The pill
    /// keeps the same inset from the right edge as the text from the left.
    let textOrigin: CGPoint

    static let low = BatteryAlertLayout(shape: .batteryLow, textOrigin: CGPoint(x: 45, y: 47.4))
    static let full = BatteryAlertLayout(shape: .batteryFull, textOrigin: CGPoint(x: 40, y: 43.6))

    /// "18% Battery", 14 semibold, white 0.86.
    static let titleSize: CGFloat = 14
    static let titleOpacity: Double = 0.86
    /// The line under it, 11 medium at 0.55 (it was 0.45; small text never
    /// goes under 0.50), up to three lines: Russian needs them.
    static let detailSize: CGFloat = 11
    static let detailOpacity: Double = 0.55
    static let detailLineLimit = 3

    /// Increase Contrast: the title goes to full white and the line to the
    /// panel's own strengthened secondary. The redraw of 2026-12-10 had
    /// dropped the setting from these two alerts altogether.
    static func titleOpacity(increaseContrast: Bool) -> Double {
        increaseContrast ? 1 : titleOpacity
    }

    static func detailOpacity(increaseContrast: Bool) -> Double {
        increaseContrast ? Theme.secondaryOpacity(increaseContrast: true) : detailOpacity
    }
    /// The pill's top, 3 pt under the title's.
    static let pillDrop: CGFloat = 3
    /// The text wraps this far before the pill.
    static let textToPill: CGFloat = 12

    /// The title's baseline: its top on the reference plus the ascent of 14
    /// semibold, so the cap height lands where the board draws it.
    func titleBaseline(notchHeight: CGFloat) -> CGFloat {
        shape.y(textOrigin.y + 13, notchHeight: notchHeight)
    }

    /// The line's first baseline, 3 pt under the title's line.
    func detailBaseline(notchHeight: CGFloat) -> CGFloat {
        titleBaseline(notchHeight: notchHeight) + 3 + Self.detailSize + 2
    }

    var textLeading: CGFloat { shape.x(textOrigin.x) }

    func pillFrame(islandWidth: CGFloat, notchHeight: CGFloat) -> CGRect {
        let size = BatteryPillLayout.size
        return CGRect(
            x: islandWidth - shape.trailing(textOrigin.x) - size.width,
            y: shape.y(textOrigin.y + Self.pillDrop, notchHeight: notchHeight),
            width: size.width, height: size.height
        )
    }

    func textWidth(islandWidth: CGFloat, notchHeight: CGFloat) -> CGFloat {
        max(0, pillFrame(islandWidth: islandWidth, notchHeight: notchHeight).minX - Self.textToPill - textLeading)
    }
}

/// Battery Low and Full Battery (spec §5.6): Isla's box under the notch with
/// the iPhone's indicator and motion in it. The title is the level ("18%
/// Battery", as iOS 26 says it), the line under it says what a click does,
/// and the pill pulses one ring every 2 s (`BatteryPill`). When Low Power
/// Mode is on — as the alert arrives, or while it shows — the pill turns
/// yellow in 0.5 s and the rings stop; there is nothing left to click. Under
/// Reduce Motion the pill stands still. Increase Contrast strengthens the
/// words and the pill, live.
struct BatteryAlertView: View {
    let activity: AmbientActivity
    let size: CGSize
    let notchHeight: CGFloat
    let reduceMotion: Bool
    /// Click Alert for Low Power Mode is approved (`LowPowerApproval`): a
    /// click turns the mode on instead of opening Battery settings.
    var clickTurnsItOn = false
    /// Low Power Mode now. Reading it needs no privilege; a test or the lab
    /// passes its own.
    var readLowPowerMode: () -> Bool = { ProcessInfo.processInfo.isLowPowerModeEnabled }
    /// A moment of the pulse to draw instead of the clock's, for the lab.
    var frozenElapsedForTests: TimeInterval?

    @ObservedObject private var appearance = SystemAppearance.shared
    @State private var appeared = Date()
    /// Low Power Mode as last read: what the alert arrived with, then what
    /// the system says when its power state changes.
    @State private var lowPowerMode: Bool
    /// When the mode came on while the alert showed, for the colour change.
    @State private var lowPowerSince: Date?

    init(
        activity: AmbientActivity, size: CGSize, notchHeight: CGFloat, reduceMotion: Bool,
        clickTurnsItOn: Bool = false,
        readLowPowerMode: @escaping () -> Bool = { ProcessInfo.processInfo.isLowPowerModeEnabled },
        frozenElapsedForTests: TimeInterval? = nil
    ) {
        self.activity = activity
        self.size = size
        self.notchHeight = notchHeight
        self.reduceMotion = reduceMotion
        self.clickTurnsItOn = clickTurnsItOn
        self.readLowPowerMode = readLowPowerMode
        self.frozenElapsedForTests = frozenElapsedForTests
        if case .batteryLow(_, let on) = activity {
            _lowPowerMode = State(initialValue: on)
        } else {
            _lowPowerMode = State(initialValue: false)
        }
    }

    private var isLow: Bool {
        if case .batteryLow = activity { return true }
        return false
    }

    private var layout: BatteryAlertLayout { isLow ? .low : .full }

    private var level: Int {
        switch activity {
        case .batteryLow(let level, _), .batteryFull(let level): return level
        default: return 0
        }
    }

    /// "18% Battery", "100% Battery": the iPhone's title since iOS 26.
    static func title(for activity: AmbientActivity) -> String {
        switch activity {
        case .batteryLow(let level, _), .batteryFull(let level): return localized("%d%% Battery", level)
        default: return ""
        }
    }

    /// The line under the title: what a click does, or that there is nothing
    /// left to do.
    static func detail(for activity: AmbientActivity, lowPowerMode: Bool, clickTurnsItOn: Bool = false) -> String {
        switch activity {
        case .batteryLow:
            if lowPowerMode { return localized("Low Power Mode is on.") }
            return clickTurnsItOn ? localized("Click to turn on Low Power Mode.") : localized("Click to open Battery settings.")
        default: return localized("You can unplug the charger.")
        }
    }

    var body: some View {
        let pill = layout.pillFrame(islandWidth: size.width, notchHeight: notchHeight)
        let textWidth = layout.textWidth(islandWidth: size.width, notchHeight: notchHeight)
        ZStack(alignment: .topLeading) {
            Text(Self.title(for: activity))
                .islandFont(BatteryAlertLayout.titleSize, weight: .semibold)
                .foregroundStyle(Color.white.opacity(BatteryAlertLayout.titleOpacity(increaseContrast: appearance.increaseContrast)))
                .lineLimit(1)
                .frame(width: textWidth, alignment: .leading)
                .islandBaseline(layout.titleBaseline(notchHeight: notchHeight))
                .offset(x: layout.textLeading)
            Text(Self.detail(for: activity, lowPowerMode: lowPowerMode, clickTurnsItOn: clickTurnsItOn))
                .islandFont(BatteryAlertLayout.detailSize, weight: .medium)
                .foregroundStyle(Color.white.opacity(BatteryAlertLayout.detailOpacity(increaseContrast: appearance.increaseContrast)))
                .lineLimit(BatteryAlertLayout.detailLineLimit)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: textWidth, alignment: .leading)
                .islandBaseline(layout.detailBaseline(notchHeight: notchHeight))
                .offset(x: layout.textLeading)
                .id(lowPowerMode)
                .transition(.opacity)
            indicator
                .frame(width: pill.width, height: pill.height)
                .offset(x: pill.minX, y: pill.minY)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(activity.accessibilityLabel)
        .onReceive(
            NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange).receive(on: RunLoop.main)
        ) { _ in
            let now = readLowPowerMode()
            guard isLow, now != lowPowerMode else { return }
            withAnimation(.easeOut(duration: BatteryPulse.lowPowerDuration)) { lowPowerMode = now }
            lowPowerSince = now && !reduceMotion ? Date() : nil
        }
    }

    private var state: BatteryPill.State {
        if !isLow { return .full }
        return lowPowerMode ? .lowPowerMode : .low
    }

    @ViewBuilder private var indicator: some View {
        let increaseContrast = appearance.increaseContrast
        if let frozen = frozenElapsedForTests {
            BatteryPill(state: state, elapsed: frozen, lowPowerElapsed: nil, increaseContrast: increaseContrast)
        } else if reduceMotion || state == .full {
            // Full Battery has no ring, and Reduce Motion draws none: the
            // still pill needs no clock.
            BatteryPill(state: state, elapsed: nil, lowPowerElapsed: nil, increaseContrast: increaseContrast)
        } else {
            TimelineView(.animation) { context in
                BatteryPill(
                    state: state,
                    elapsed: context.date.timeIntervalSince(appeared),
                    lowPowerElapsed: lowPowerSince.map { context.date.timeIntervalSince($0) },
                    increaseContrast: increaseContrast
                )
            }
        }
    }
}
