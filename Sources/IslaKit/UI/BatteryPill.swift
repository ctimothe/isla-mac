import SwiftUI

/// The battery alerts' indicator (spec §5.6): the iPhone's low-battery pill
/// and its pulse, measured from 60 fps iOS 26 footage (docs/design/research/
/// apple-island-battery-alert-motion.md, "Build sheet: the pulse and the Low
/// Power Mode colour change", 2026-12-10). It replaced a 70 × 40 capsule of
/// Isla's own whose level blinked once a second.
///
/// The footage's pill is 1386 × 917 px; here it is scaled to a 40 pt height,
/// so every length below is the clip's pixels times 40 / 917, and every one
/// is **[Measured]** unless its comment says otherwise. The ring's sizes are
/// multiples of the level bar's height `H`, as the build sheet gives them.
enum BatteryPillLayout {
    /// Clip pixels to points.
    static let k: CGFloat = 40.0 / 917
    /// A stadium 1.51 : 1.
    static let size = CGSize(width: 1386 * k, height: 40)

    /// The body, 704 × 366 px, corner about a third of its height; the nub
    /// 41 px wide after a 34 px gap, 0.38 of the body's height tall. Body
    /// and nub together are centred in the pill.
    static let bodySize = CGSize(width: 704 * k, height: 366 * k)
    static var bodyRadius: CGFloat { bodySize.height * 0.34 }
    static let nubGap: CGFloat = 34 * k
    static let nubSize = CGSize(width: 41 * k, height: 366 * k * 0.38)

    static var body: CGRect {
        let x = (size.width - (bodySize.width + nubGap + nubSize.width)) / 2
        return CGRect(x: x, y: (size.height - bodySize.height) / 2, width: bodySize.width, height: bodySize.height)
    }

    static var nub: CGRect {
        CGRect(x: body.maxX + nubGap, y: (size.height - nubSize.height) / 2, width: nubSize.width, height: nubSize.height)
    }

    /// The level bar, 120 × 264 px, 60 px in from the body's left edge and
    /// centred in its height. `H`, the unit of the ring.
    static let barSize = CGSize(width: 120 * k, height: 264 * k)
    static let barInset: CGFloat = 60 * k
    static var barRadius: CGFloat { barSize.width * 0.42 }
    static var barHeight: CGFloat { barSize.height }

    /// The bar for a state: the low bar; in Low Power Mode 1.19 times wider
    /// and 0.95 times as tall (143 × 250 px); full, the body less the bar's
    /// inset at each end (Full Battery's, which the iPhone does not have).
    static func bar(for state: BatteryPill.State) -> CGRect {
        var bar = barSize
        switch state {
        case .low: break
        case .lowPowerMode: bar = CGSize(width: bar.width * 1.19, height: bar.height * 0.95)
        case .full: bar.width = bodySize.width - 2 * barInset
        }
        return CGRect(x: body.minX + barInset, y: (size.height - bar.height) / 2, width: bar.width, height: bar.height)
    }
}

/// The pulse and the change to Low Power Mode, as functions of time, so the
/// motion is a test and the view only draws a frame.
enum BatteryPulse {
    /// One ring per period, never two; about 0.2 s of stillness at its end.
    static let period: TimeInterval = 2.0
    /// When the first ring leaves, after the alert arrived: the design
    /// board's 0.7 s, once the outline's spring (`Theme.islandSpring`, 0.5 s)
    /// has settled and the text is in. Isla's, not Apple's.
    static let delay: TimeInterval = 0.7
    /// The colour change to Low Power Mode settles in about 0.5 s.
    static let lowPowerDuration: TimeInterval = 0.5

    /// The ring at one moment of its period.
    struct Ring: Equatable {
        /// Half its width and half its height, in points.
        var halfSize: CGSize
        var lineWidth: CGFloat
        /// Its corner as a share of half its shorter side: the bar's rounded
        /// outline at birth, 1 (a circle) from 1.18 s.
        var roundness: CGFloat
        var opacity: Double
    }

    /// Half-width and half-height in `H` by time, from the build sheet
    /// (seconds; a circle by 1.18 s, 1.36 H from 1.5 s).
    static let ringShape: [(TimeInterval, CGFloat, CGFloat)] = [
        (0, 0.33, 0.58), (0.12, 0.41, 0.67), (0.26, 0.53, 0.77), (0.44, 0.69, 0.88), (0.66, 0.88, 1.00),
        (0.91, 1.07, 1.13), (1.18, 1.24, 1.24), (1.33, 1.31, 1.29), (1.5, 1.36, 1.36), (2.0, 1.36, 1.36),
    ]
    /// Full by 0.32 s, held to 0.69 s, gone by 1.78 s.
    static let ringOpacity: [(TimeInterval, Double)] = [
        (0, 0), (0.32, 1), (0.69, 1), (0.83, 0.65), (0.92, 0.5), (1.08, 0.3), (1.33, 0.15), (1.5, 0.05),
        (1.78, 0), (2.0, 0),
    ]
    /// The stroke thickens from 0.064 H to 0.114 H by 1.5 s.
    static let ringLineWidth: (start: CGFloat, end: CGFloat, by: TimeInterval) = (0.064, 0.114, 1.5)

    /// The bar flashes pink with each ring and never changes size.
    static let barFlash: [(TimeInterval, RGB)] = [
        (0, 0xFF4450), (0.28, 0xFE979F), (0.82, 0xFE979F), (1.03, 0xFF848C), (1.33, 0xFF666E),
        (1.56, 0xFF535D), (1.84, 0xFF4450), (2.0, 0xFF4450),
    ].map { ($0.0, RGB($0.1)) }

    /// The change to Low Power Mode, seconds from its start: a fast start and
    /// a long ease-out, read frame by frame from the clip.
    static let lowPowerPill: [(TimeInterval, RGB)] = [
        (0, 0x2D0F0F), (0.03, 0x4E1916), (0.07, 0x792C21), (0.11, 0xAD4E2B), (0.16, 0xD37234), (0.21, 0xE98F38),
        (0.28, 0xF5A639), (0.35, 0xFEB53B), (0.5, 0xFDBD38),
    ].map { ($0.0, RGB($0.1)) }
    static let lowPowerBar: [(TimeInterval, RGB)] = [
        (0, 0xFF4450), (0.07, 0xFF5F52), (0.11, 0xFE6F4C), (0.16, 0xFE8445), (0.21, 0xFF9742), (0.26, 0xFEA33D),
        (0.32, 0xFEB03E), (0.44, 0xFFB93A), (0.5, 0xFDBD3A),
    ].map { ($0.0, RGB($0.1)) }
    /// The body and the nub go black by about 0.4 s.
    static let lowPowerBody: [(TimeInterval, RGB)] = [
        (0, 0x861F25), (0.07, 0x5F181D), (0.14, 0x360E11), (0.22, 0x1B0608), (0.4, 0x000000),
    ].map { ($0.0, RGB($0.1)) }

    /// The ring `elapsed` seconds after the alert arrived, or nil before the
    /// first one leaves.
    static func ring(elapsed: TimeInterval) -> Ring? {
        guard elapsed >= delay else { return nil }
        let t = (elapsed - delay).truncatingRemainder(dividingBy: period)
        let h = BatteryPillLayout.barHeight
        let progress = min(t / ringLineWidth.by, 1)
        return Ring(
            halfSize: CGSize(
                width: sample(ringShape.map { ($0.0, $0.1) }, at: t) * h,
                height: sample(ringShape.map { ($0.0, $0.2) }, at: t) * h
            ),
            lineWidth: (ringLineWidth.start + (ringLineWidth.end - ringLineWidth.start) * progress) * h,
            // The bar's own corner (0.42 of its width, about 0.56 of half
            // its shorter side) opening to a circle by 1.18 s.
            roundness: 0.56 + 0.44 * min(t / 1.18, 1),
            opacity: sample(ringOpacity, at: t)
        )
    }

    /// The bar's colour while the rings run.
    static func barColour(elapsed: TimeInterval) -> RGB {
        guard elapsed >= delay else { return barFlash[0].1 }
        return sample(barFlash, at: (elapsed - delay).truncatingRemainder(dividingBy: period))
    }

    /// Linear between the stops; held at either end.
    static func sample(_ stops: [(TimeInterval, CGFloat)], at t: TimeInterval) -> CGFloat {
        CGFloat(sample(stops.map { ($0.0, RGB(scalar: Double($0.1))) }, at: t).r)
    }

    static func sample(_ stops: [(TimeInterval, Double)], at t: TimeInterval) -> Double {
        sample(stops.map { ($0.0, RGB(scalar: $0.1)) }, at: t).r
    }

    static func sample(_ stops: [(TimeInterval, RGB)], at t: TimeInterval) -> RGB {
        guard let first = stops.first, let last = stops.last else { return RGB(0) }
        if t <= first.0 { return first.1 }
        if t >= last.0 { return last.1 }
        for (a, b) in zip(stops, stops.dropFirst()) where t <= b.0 {
            let f = (t - a.0) / (b.0 - a.0)
            return a.1.mixed(with: b.1, by: f)
        }
        return last.1
    }

    /// An sRGB colour as numbers, so keyframes can be mixed and compared.
    struct RGB: Equatable {
        var r: Double
        var g: Double
        var b: Double

        init(_ hex: Int) {
            r = Double((hex >> 16) & 0xFF) / 255
            g = Double((hex >> 8) & 0xFF) / 255
            b = Double(hex & 0xFF) / 255
        }

        init(scalar: Double) {
            r = scalar
            g = scalar
            b = scalar
        }

        func mixed(with other: RGB, by f: Double) -> RGB {
            var mix = self
            mix.r += (other.r - r) * f
            mix.g += (other.g - g) * f
            mix.b += (other.b - b) * f
            return mix
        }

        /// This colour with no channel darker than `floor`'s.
        func raised(to floor: RGB) -> RGB {
            var raised = self
            raised.r = max(r, floor.r)
            raised.g = max(g, floor.g)
            raised.b = max(b, floor.b)
            return raised
        }

        var color: Color { Color(.sRGB, red: r, green: g, blue: b) }
    }
}

/// The pill itself, drawn at one moment.
struct BatteryPill: View {
    enum State: Equatable {
        /// Battery Low: the dark red pill, the ring and the flash.
        case low
        /// Battery Low with Low Power Mode on: yellow #FDBD38, the battery
        /// black, no ring.
        case lowPowerMode
        /// Full Battery, which the iPhone does not have: the low pill
        /// recoloured in the system green at the red's ratios (the pill about
        /// 18 % of the bar's colour over black, the body about 52 %), the
        /// level full, no ring. The design canvas's, 2026-12-10.
        case full
    }

    let state: State
    /// Seconds since the alert arrived; nil for the still pill (Reduce
    /// Motion), which draws no ring.
    var elapsed: TimeInterval?
    /// Seconds since Low Power Mode came on while the alert showed, for the
    /// 0.5 s change; nil when it was already on as the alert arrived.
    var lowPowerElapsed: TimeInterval?
    /// Increase Contrast (`colours(for:elapsed:lowPowerElapsed:increaseContrast:)`).
    var increaseContrast = false

    typealias RGB = BatteryPulse.RGB

    struct Colours {
        var pill: RGB
        var body: [RGB]
        var nub: RGB
        var bar: RGB
        /// A line round the battery's body, under Increase Contrast only.
        var edge: RGB?
    }

    /// The system red and green Increase Contrast swaps in, the values
    /// `Theme.lowBatteryRedContrast` and `chargingGreenContrast` hold.
    static let contrastRed = RGB(0xFF6961)
    static let contrastGreen = RGB(0x30DB5B)

    /// The footage's colours, untouched unless Increase Contrast is on. There
    /// the bar on the body is 2.8:1 and the body on the pill 1.9:1, a battery
    /// that melts into its own capsule, so with the setting on the body gets
    /// an edge and the nub and the bar take the system's contrast red (green
    /// when full), which holds 3:1 at every moment of the flash. Low Power
    /// Mode's black on yellow is past 12:1 and stays as it is.
    static func colours(
        for state: State, elapsed: TimeInterval?, lowPowerElapsed: TimeInterval?, increaseContrast: Bool
    ) -> Colours {
        switch state {
        case .low:
            var colours = Colours(
                pill: RGB(0x2D0F0F), body: [RGB(0x861F25), RGB(0x7B1D23)], nub: RGB(0x791B21),
                bar: elapsed.map(BatteryPulse.barColour(elapsed:)) ?? RGB(0xFF4450)
            )
            if increaseContrast {
                colours.nub = contrastRed
                colours.bar = colours.bar.raised(to: contrastRed)
                colours.edge = contrastRed
            }
            return colours
        case .lowPowerMode:
            let t = lowPowerElapsed ?? BatteryPulse.lowPowerDuration
            let body = BatteryPulse.sample(BatteryPulse.lowPowerBody, at: t)
            return Colours(
                pill: BatteryPulse.sample(BatteryPulse.lowPowerPill, at: t), body: [body, body], nub: body,
                bar: BatteryPulse.sample(BatteryPulse.lowPowerBar, at: t)
            )
        case .full:
            var colours = Colours(
                pill: RGB(0x09260F), body: [RGB(0x196D2E)], nub: RGB(0x196D2E), bar: RGB(0x30D158)
            )
            if increaseContrast {
                colours.nub = contrastGreen
                colours.bar = contrastGreen
                colours.edge = contrastGreen
            }
            return colours
        }
    }

    var body: some View {
        let layout = BatteryPillLayout.self
        let colours = Self.colours(
            for: state, elapsed: elapsed, lowPowerElapsed: lowPowerElapsed, increaseContrast: increaseContrast
        )
        let bar = layout.bar(for: state)
        ZStack(alignment: .topLeading) {
            // Circular ends: the footage's pill is a stadium, and the
            // continuous capsule's ends pinched at their tips at this size.
            Capsule(style: .circular).fill(colours.pill.color)
            RoundedRectangle(cornerRadius: layout.bodyRadius, style: .continuous)
                .fill(LinearGradient(colors: colours.body.map(\.color), startPoint: .leading, endPoint: .trailing))
                .overlay {
                    if let edge = colours.edge {
                        RoundedRectangle(cornerRadius: layout.bodyRadius, style: .continuous)
                            .strokeBorder(edge.color, lineWidth: 1)
                    }
                }
                .frame(width: layout.body.width, height: layout.body.height)
                .offset(x: layout.body.minX, y: layout.body.minY)
            Capsule(style: .continuous)
                .fill(colours.nub.color)
                .frame(width: layout.nub.width, height: layout.nub.height)
                .offset(x: layout.nub.minX, y: layout.nub.minY)
            RoundedRectangle(cornerRadius: layout.barRadius, style: .continuous)
                .fill(colours.bar.color)
                .frame(width: bar.width, height: bar.height)
                .offset(x: bar.minX, y: bar.minY)
            if state == .low, let elapsed, let ring = BatteryPulse.ring(elapsed: elapsed) {
                // Centred on the bar, over the body, and kept inside the
                // pill by its clip, as the footage keeps it.
                let width = ring.halfSize.width * 2
                let height = ring.halfSize.height * 2
                // Circular corners: a continuous corner at half the side
                // does not close into a circle.
                RoundedRectangle(cornerRadius: ring.roundness * min(width, height) / 2, style: .circular)
                    .strokeBorder((colours.edge ?? RGB(0xFF4450)).color, lineWidth: ring.lineWidth)
                    .frame(width: width, height: height)
                    .opacity(ring.opacity)
                    .offset(x: bar.midX - width / 2, y: bar.midY - height / 2)
            }
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
        .clipShape(Capsule(style: .circular))
        .accessibilityHidden(true)
    }
}
