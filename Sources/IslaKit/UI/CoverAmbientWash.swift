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
struct CoverAmbientWash: View {
    let tint: NSColor
    var center: UnitPoint = UnitPoint(x: 0.18, y: 0.38)
    var startRadius: CGFloat = 6
    var endRadius: CGFloat = 230
    var peakOpacity: Double = Self.playerPeakOpacity
    var reduceTransparency: Bool
    var increaseContrast: Bool
    var reduceMotion: Bool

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
            peakOpacity: peakOpacity,
            reduceTransparency: reduceTransparency,
            increaseContrast: increaseContrast
        )
        if alpha > 0 {
            let color = Color(nsColor: tint)
            RadialGradient(
                stops: [
                    .init(color: color.opacity(alpha), location: 0),
                    .init(color: color.opacity(alpha * 0.35), location: 0.42),
                    .init(color: .clear, location: 1),
                ],
                center: center,
                startRadius: startRadius,
                endRadius: endRadius
            )
            .animation(Theme.trackSwap(reduceMotion: reduceMotion), value: tint)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
