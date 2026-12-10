import AppKit
import SwiftUI

/// The sidebar of Settings (redesign 2026-10-15, spec §10; neutral tiles in the
/// design target, 2026-12-10): six rows 32 apart, a 20 pt neutral tile with a
/// white glyph, a 13 pt label in `labelColor`, and the selected row filled with
/// the system accent under a white label, as System Settings draws its
/// selection while you use it.
///
/// A long name truncates at its tail and says the whole of itself in a tooltip:
/// the label is cut to `SettingsLayout.sidebarLabelWidth` so it can never run
/// under the form. To an assistive client the column is one group named "Settings
/// sections", and each row is a button that says whether it is the selected one.
struct SettingsSidebar: View {
    @Binding var selection: SettingsSection

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sidebarRowPitch - SettingsLayout.sidebarRowHeight) {
            ForEach(SettingsSection.allCases) { section in
                row(section)
            }
        }
        .frame(width: SettingsLayout.sidebarWidth, alignment: .topLeading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(localized("Settings sections"))
    }

    private func row(_ section: SettingsSection) -> some View {
        let isSelected = section == selection
        return Button {
            selection = section
        } label: {
            HStack(spacing: SettingsLayout.sidebarLabelInset - SettingsLayout.sidebarIconInset - SettingsLayout.sidebarIconSide) {
                SettingsSectionIcon(glyph: section.glyph, isSelected: isSelected)
                    .padding(.leading, SettingsLayout.sidebarIconInset)
                // Regular whether selected or not: System Settings does not
                // bolden its selection, the fill says it.
                Text(section.title)
                    .islandFont(SettingsLayout.labelRole, weight: .regular)
                    .foregroundStyle(isSelected ? Color.white : Theme.settingsLabel)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(width: SettingsLayout.sidebarLabelWidth, alignment: .leading)
                Spacer(minLength: 0)
            }
            .frame(width: SettingsLayout.sidebarWidth, height: SettingsLayout.sidebarRowHeight, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: SettingsLayout.sidebarSelectionRadius, style: .continuous)
                    .fill(isSelected ? Theme.settingsSidebarSelection : .clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: SettingsLayout.sidebarSelectionRadius, style: .continuous))
        }
        .buttonStyle(PanelButtonStyle())
        // The whole name, where a pointer rests on a truncated one.
        .help(section.title)
        .accessibilityLabel(section.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// The tile at the head of a sidebar row: a 20 pt rounded square in white at
/// 0.12 (0.22 under the selected row's accent, so it stays a tile on it) and a
/// white glyph 13 pt tall. The same neutral tile for every section, so the
/// sidebar carries no colour but its selection (design target 2026-12-10: the
/// ten coloured System Settings icons it replaces made the sidebar the loudest
/// thing in the panel).
/// Decoration: the row's label already says what it is.
struct SettingsSectionIcon: View {
    let glyph: IslandGlyph
    var isSelected = false

    var body: some View {
        RoundedRectangle(cornerRadius: SettingsLayout.sidebarIconRadius, style: .continuous)
            .fill(Color.white.opacity(isSelected ? SettingsLayout.sidebarTileSelectedOpacity : SettingsLayout.sidebarTileOpacity))
            .overlay {
                GlyphImage(glyph, pointSize: SettingsLayout.sidebarGlyphSide)
                    .foregroundStyle(Theme.settingsIconGlyph)
            }
            .frame(width: SettingsLayout.sidebarIconSide, height: SettingsLayout.sidebarIconSide)
            .accessibilityHidden(true)
    }
}

/// The stand-in for Apple Music's icon in Connections, drawn when the Music app
/// is not installed: the system colour as a gentle top-to-bottom gradient
/// (the way IconServices draws its own tiles) and a white symbol.
struct DrawnPaneTile: View {
    let symbol: String
    let tint: Theme.SettingsTint
    var side: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: side * SettingsLayout.sidebarIconRadius / SettingsLayout.sidebarIconSide, style: .continuous)
            .fill(LinearGradient(
                colors: [tint.color.opacity(0.88), tint.color],
                startPoint: .top, endPoint: .bottom
            ))
            .overlay {
                GlyphImage(IslandGlyph(rawValue: symbol) ?? .gear, pointSize: side * 0.56)
                    .foregroundStyle(Theme.settingsIconGlyph)
            }
            // Decoration: the row's title says what it is, and the symbol's
            // own name ("Song") was one more stop for VoiceOver.
            .accessibilityHidden(true)
    }
}

/// The fallback for Spotify's icon, drawn when Spotify is not installed: a green
/// disc and three arcs. Connections lists Spotify whether or not it is
/// installed, because its row is where the account is connected.
///
/// It used to be the only Spotify mark Settings had and it looked fake — the
/// owner said so — next to the real icons of the apps on his Mac. Now the real
/// icon comes from the person's own copy of the app (`AppIcons`), and this
/// stays as the stand-in for a Mac that has none. It is drawn rather than
/// shipped as an image on purpose: this is the one place the app names a brand it does not
/// own, so no asset of the brand's travels in the bundle (and
/// `test-branding.sh` has nothing to look at). The real icons never do either:
/// they are read from `/Applications` at runtime and never copied.
struct SpotifyMark: View {
    var body: some View {
        Circle()
            .fill(Theme.spotifyMark)
            .overlay {
                SpotifyArcs()
                    .stroke(Theme.spotifyMarkInk, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                    .padding(.horizontal, 3)
                    .padding(.vertical, 4)
            }
    }
}

private struct SpotifyArcs: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for index in 0..<3 {
            let y = rect.minY + rect.height * (0.18 + 0.30 * CGFloat(index))
            let half = rect.width * (0.5 - 0.08 * CGFloat(index))
            path.move(to: CGPoint(x: rect.midX - half, y: y + rect.height * 0.09))
            path.addQuadCurve(
                to: CGPoint(x: rect.midX + half, y: y + rect.height * 0.09),
                control: CGPoint(x: rect.midX, y: y - rect.height * 0.10)
            )
        }
        return path
    }
}
