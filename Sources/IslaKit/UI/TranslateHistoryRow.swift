import SwiftUI

/// One row of the History list (spec §11): 40 tall, the source (12.5 medium) over
/// the answer (11.5, secondary), and on the right the pair — "EN → RU", 10.5
/// semibold tertiary, tracked 0.4 — over the age. One button: a click restores.
struct TranslateHistoryRow: View {
    let entry: TranslationHistory.Entry
    let now: Date
    let showsRule: Bool
    let restore: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: restore) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.source)
                        .islandFont(.reading, weight: .medium)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(entry.result)
                        .islandFont(.body, weight: .regular)
                        .foregroundStyle(Theme.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(entry.pairLabel)
                        .islandFont(.caption, weight: .semibold)
                        .tracking(0.4)
                        .foregroundStyle(Theme.tertiary)
                    Text(ClipboardAge.text(of: entry.date, now: now))
                        .islandFont(.caption, weight: .regular)
                        .foregroundStyle(Theme.tertiary)
                }
                .lineLimit(1)
            }
            .padding(.horizontal, TranslateLayout.historyRowInset)
            .padding(.top, 4)
            .frame(height: TranslateLayout.historyRowHeight, alignment: .top)
            .background(
                RoundedRectangle(cornerRadius: ClipboardLayout.rowRadius, style: .continuous)
                    .fill(hovering ? Theme.clipboardWell : Color.clear)
            )
            .overlay(alignment: .top) {
                if showsRule {
                    Rectangle().fill(Theme.hairline).frame(height: 0.5)
                        .padding(.horizontal, TranslateLayout.historyRowInset)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PanelButtonStyle())
        .onHover { hovering = $0 }
        // One element named for what it holds, and still a button: collapsing
        // the children drops the trait the `Button` would have given it.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(SpokenLanguage.pair(
            entry.source, separator: ", ", translation: entry.result, language: entry.to.code
        )))
        .accessibilityValue("\(entry.pairLabel), \(ClipboardAge.text(of: entry.date, now: now))")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { restore() }
    }
}
