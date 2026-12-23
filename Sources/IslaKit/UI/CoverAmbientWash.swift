import AppKit
import SwiftUI

/// A whispered radial atmosphere derived from the playing track's cover tint
/// (`CoverTint`), cast onto the obsidian interior of the open player and lyric
/// stage.
///
/// Kept deliberately restrained (peak opacity at most 0.16, zero under Reduce
/// Transparency, Increase Contrast, or a greyscale/missing cover) so the island
/// reads as matte black glass catching light from the artwork without ever
/// compromising text contrast or turning into a neon backdrop.
///
/// Drawn by the panel's body (`NotchContentView.coverLight`), not by the panes.
/// Each pane drew its own, and a pane starts under the header row and ends over
/// the dots: the player's light stopped at 0.087 along the header and 0.045
/// along the dots, two straight lines that made it a tinted box inside the
/// island. It runs to the outline's own edge now, and rises out of the black
/// under the header row (`strength(atDepth:)`).
struct CoverAmbientWash: View {
    let tint: NSColor
    let cast: Cast
    var reduceTransparency: Bool
    var increaseContrast: Bool
    var reduceMotion: Bool
    /// The open's first pass, which builds the flight's two ends alone
    /// (`MediaPane.holdsBackRest`): the light waits for the pass after it.
    var holdsBack = false
    @State private var released = false

    /// Where a surface's light falls, from the body's left edge and from the
    /// header row's foot.
    struct Cast: Equatable {
        /// A share of the body's width.
        var centreX: CGFloat
        /// Points under the header row.
        var centreY: CGFloat
        var startRadius: CGFloat
        var endRadius: CGFloat
        var peakOpacity: Double
    }

    /// The two surfaces that carry the cover's light: the player's from behind
    /// its cover, the stage's from over the sung line.
    nonisolated static func cast(for surface: NotchViewModel.Surface) -> Cast? {
        switch surface {
        case .player:
            return Cast(centreX: 0.16, centreY: 58, startRadius: 8, endRadius: 210, peakOpacity: playerPeakOpacity)
        case .stage:
            return Cast(centreX: 0.5, centreY: 36, startRadius: 12, endRadius: 280, peakOpacity: stagePeakOpacity)
        case .tray, .drop, .clipboard, .translate, .settings, .welcome:
            return nil
        }
    }

    /// How far under the header row the light takes to reach its strength.
    static let riseDepth: CGFloat = 56

    /// The share of the light drawn `depth` points under the header row: none
    /// at the row's foot, all of it from `riseDepth` down, easing at both ends
    /// so neither shows as a line.
    ///
    /// None in the row itself. The camera's cut-out hangs through it and is as
    /// black as black gets: light beside it draws the cut-out's outline.
    nonisolated static func strength(atDepth depth: CGFloat) -> Double {
        let t = Double(min(max(depth / riseDepth, 0), 1))
        return t * t * (3 - 2 * t)
    }

    /// Restrained peak alpha on the player and the taller lyric stage: visible
    /// as subtle OLED light falloff on matte black, well below any threshold
    /// that would erode secondary or tertiary label contrast.
    static let playerPeakOpacity: Double = 0.14
    static let stagePeakOpacity: Double = 0.11
    static let maximumPeakOpacity: Double = 0.16
    /// Under this sRGB saturation the tint is the white fallback (missing or
    /// monochrome artwork), so no grey haze is cast over obsidian black.
    static let minimumChromaSaturation: Double = 0.08

    /// Pure decision of how strong the wash draws, held by `CoverAmbientWashTests`.
    nonisolated static func effectiveOpacity(
        tint: NSColor,
        peakOpacity: Double,
        reduceTransparency: Bool,
        increaseContrast: Bool
    ) -> Double {
        guard !reduceTransparency, !increaseContrast, peakOpacity > 0 else { return 0 }
        guard let srgb = tint.usingColorSpace(.sRGB) else { return 0 }
        let hsb = CoverTint.hsb(
            red: Double(srgb.redComponent),
            green: Double(srgb.greenComponent),
            blue: Double(srgb.blueComponent)
        )
        guard hsb.saturation >= minimumChromaSaturation else { return 0 }
        return min(peakOpacity, maximumPeakOpacity)
    }

    var body: some View {
        let alpha = Self.effectiveOpacity(
            tint: tint,
            peakOpacity: cast.peakOpacity,
            reduceTransparency: reduceTransparency,
            increaseContrast: increaseContrast
        )
        ZStack {
            Color.clear
            if alpha > 0, MediaPane.showsRest(holdsBack: holdsBack, released: released) {
                light(alpha: alpha)
            }
        }
        // From the first pass on, so a close, which unstages the body as it
        // removes it, never puts out a light that is fading.
        .onChange(of: holdsBack, initial: true) { _, held in if !held { released = true } }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func light(alpha: Double) -> some View {
        let color = Color(nsColor: tint)
        return GeometryReader { proxy in
            RadialGradient(
                stops: [
                    .init(color: color.opacity(alpha), location: 0),
                    .init(color: color.opacity(alpha * 0.35), location: 0.42),
                    .init(color: .clear, location: 1),
                ],
                center: UnitPoint(x: cast.centreX, y: cast.centreY / max(proxy.size.height, 1)),
                startRadius: cast.startRadius,
                endRadius: cast.endRadius
            )
        }
        .mask {
            VStack(spacing: 0) {
                LinearGradient(stops: Self.riseStops, startPoint: .top, endPoint: .bottom)
                    .frame(height: Self.riseDepth)
                Color.black
            }
        }
        .animation(Theme.trackSwap(reduceMotion: reduceMotion), value: tint)
    }

    /// `strength(atDepth:)` as a gradient, in eighths.
    private static let riseStops: [Gradient.Stop] = (0...8).map { step in
        let share = CGFloat(step) / 8
        return Gradient.Stop(color: .black.opacity(strength(atDepth: share * riseDepth)), location: share)
    }
}
