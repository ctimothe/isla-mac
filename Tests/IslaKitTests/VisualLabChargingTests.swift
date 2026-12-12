import SwiftUI
import XCTest
@testable import IslaKit

/// The two Charging activities (spec §19.4, amended 2026-10-26) in the lab:
/// MagSafe's ring and USB-C's battery, and the states both share.
extension VisualLabPillTests {
    func testChargingVariants() async throws {
        let session = try makeSession()
        let shoot = LabPhotographer(session: session, surface: "pill")
        let size = Self.pillSize
        let cases: [(String, AmbientActivity, [LabVariant], String?)] = [
            ("charger-magsafe", .charging(level: 64, isCharging: true, port: .magSafe, watts: 140),
             [.base, .light, .contrast, .russian], "MagSafe: the ring drawn to the level, the bolt inside it."),
            ("charger-usbc-watts", .charging(level: 64, isCharging: true, port: .usbC, watts: 61),
             [.base, .light, .contrast, .russian], "USB-C: the adapter's watts, the battery with the bolt."),
            ("charger-usbc-no-watts", .charging(level: 64, isCharging: true, port: .usbC), [.base], nil),
            ("charger-magsafe-low", .charging(level: 12, isCharging: true, port: .magSafe), [.base, .contrast],
             "20 percent or less is red, stroke and all."),
            ("charger-usbc-low", .charging(level: 12, isCharging: true, port: .usbC, watts: 61), [.base], nil),
            ("charger-magsafe-held", .charging(level: 80, isCharging: false, port: .magSafe, hold: .onHold),
             [.base, .russian], "Held at the Optimized Charging limit: MagSafe, then On Hold, dimmer, in white."),
            ("charger-usbc-held", .charging(level: 80, isCharging: false, port: .usbC, watts: 61, hold: .onHold),
             [.base, .light, .russian],
             "The owner's 61 W USB-C charger held at 80 percent (2026-10-26): the watts stay, On Hold after them."),
            ("charger-adapter-held", .charging(level: 80, isCharging: false, port: .adapter, hold: .onHold), [.base],
             "No port or watts to name: Charging On Hold on its own."),
            ("charger-usbc-not-charging", .charging(level: 80, isCharging: false, port: .usbC, watts: 61,
                                                     hold: .notCharging), [.base, .russian],
             "Any other reason (heat, a fault, an unknown bit): 61 W Not Charging."),
            ("charger-usbc-charged", .charging(level: 100, isCharging: false, port: .usbC, watts: 61), [.base], nil),
        ]
        for (name, activity, variants, notes) in cases {
            try await shoot.shoot(name, variants: variants, size: size, notes: notes) { variant in
                Self.scene(try await self.pill(session, configure: { $0.ambient = activity }), variant, height: size.height)
            }
        }
    }
}

/// Battery Low and Full Battery (spec §5.6) in the lab: the box under the
/// notch at rest, in English and Russian, and the pill's pulse and its change
/// to Low Power Mode as frames, three times their size.
extension VisualLabPillTests {
    func testBatteryAlertVariants() async throws {
        let session = try makeSession()
        let shoot = LabPhotographer(session: session, surface: "pill")
        let alert = CGSize(width: Self.pillSize.width, height: 150)
        let cases: [(String, AmbientActivity, [LabVariant], String?)] = [
            ("battery-low", .batteryLow(level: 18, lowPowerMode: false), [.base, .light, .russian, .w480],
             "18% Battery: the Medium box, the line says a click opens Battery settings, the iPhone's red pill."),
            ("battery-low-power-mode", .batteryLow(level: 18, lowPowerMode: true), [.base, .russian],
             "Low Power Mode already on: the yellow pill, the battery black, no ring, nothing to click."),
            ("battery-full", .batteryFull(level: 100), [.base, .light, .russian],
             "100% Battery: the Small box, the pill in green with the level full, no ring."),
        ]
        for (name, activity, variants, notes) in cases {
            try await shoot.shoot(name, variants: variants, size: alert, notes: notes) { variant in
                Self.scene(try await self.pill(session, configure: { $0.ambient = activity }), variant, height: alert.height)
            }
        }
        let pulse: [TimeInterval] = [0, 0.12, 0.26, 0.44, 0.66, 0.91, 1.18, 1.5, 1.9]
        let change: [TimeInterval] = [0, 0.07, 0.11, 0.16, 0.21, 0.28, 0.35, 0.5]
        let frames = CGSize(width: 1400, height: 330)
        try await shoot.shoot("battery-pill-frames", variants: [.base], size: frames,
                              notes: "Top: one ring, seconds after it leaves the bar. Bottom: the change to Low Power Mode, seconds from its start.") { _ in
            AnyView(VStack(alignment: .leading, spacing: 24) {
                HStack(spacing: 16) {
                    ForEach(pulse, id: \.self) { t in
                        BatteryPill(state: .low, elapsed: BatteryPulse.delay + t).scaleEffect(2).frame(width: 125, height: 84)
                    }
                }
                HStack(spacing: 16) {
                    ForEach(change, id: \.self) { t in
                        BatteryPill(state: .lowPowerMode, elapsed: nil, lowPowerElapsed: t).scaleEffect(2).frame(width: 125, height: 84)
                    }
                }
            }
            .padding(40)
            .frame(width: frames.width, height: frames.height, alignment: .topLeading)
            .background(Color(white: 0.12)))
        }
    }
}
