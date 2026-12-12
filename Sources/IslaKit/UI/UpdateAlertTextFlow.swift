import AppKit

/// How the update alert's title and the lines under it are set (spec §5.6,
/// canvas boards AlertUpdate and AlertUpdateRu): on fixed baselines while
/// each fits the width it has, in a block that flows when it does not.
///
/// English fits one line each, so its words stand where the reference put
/// them. Russian does not — "Isla 0.5.1 готова к установке" and "Когда всё
/// будет готово, Isla перезапустится." each take two lines beside the glyph —
/// and a clipped sentence in the one place that says what Install does is the
/// worse of the two failures, so the block lays out by what the words need.
/// Pure and measured with the font the view draws, so a string that would not
/// fit is a test and not something seen on a Mac that runs in Russian.
struct UpdateAlertTextFlow: Equatable {
    /// A line under the title. A summary does not wrap: it is a teaser, cut at
    /// its tail; the sentence that says what Install does is the one that
    /// must be read whole.
    struct Line: Equatable {
        let text: String
        let wraps: Bool
    }

    /// A line to draw, and the lines it takes.
    struct Row: Equatable {
        let text: String
        let lines: Int
    }

    /// 1 or 2.
    let titleLines: Int
    /// What is drawn under the title, in order: at most two lines in all.
    let rows: [Row]
    /// Whether the block centres on the glyph (two title lines, or what the
    /// lines need) rather than standing on the fixed baselines.
    let flows: Bool

    typealias Layout = UpdateAlertLayout

    /// `width` is the text's: `UpdateAlertLayout.textWidth`.
    static func make(title: String, lines: [Line], width: CGFloat) -> UpdateAlertTextFlow {
        let titleLines = min(
            Layout.flowTitleLines, count(title, size: Layout.titleSize, weight: .semibold, width: width)
        )
        var rows = lines.map { line in
            Row(
                text: line.text,
                lines: line.wraps
                    ? min(Layout.flowDetailLines, count(line.text, size: Layout.detailSize, weight: .medium, width: width))
                    : 1
            )
        }
        // The block holds two lines under the title. When the lines need more,
        // the first gives way: with a summary that is the summary, and what
        // Install does is kept whole.
        while rows.count > 1, rows.reduce(0, { $0 + $1.lines }) > Layout.flowDetailLines {
            rows.removeFirst()
        }
        let fixed = titleLines == 1 && rows.reduce(0, { $0 + $1.lines }) <= Layout.flowDetailLines
        return UpdateAlertTextFlow(titleLines: titleLines, rows: rows, flows: !fixed)
    }

    /// Measured this much narrower than the text's width: AppKit and SwiftUI
    /// break lines a hair apart, and a title that fits by a point here must not
    /// be one SwiftUI cuts with an ellipsis. A block that flows holds a line
    /// more, so erring narrow costs nothing.
    private static let slack: CGFloat = 4

    /// How many lines `text` takes at `width` in the alert's own type: the
    /// size and weight, its tracking, wrapped at words.
    static func count(_ text: String, size: CGFloat, weight: NSFont.Weight, width: CGFloat) -> Int {
        let font = NSFont.systemFont(ofSize: size, weight: weight)
        let box = (text as NSString).boundingRect(
            with: CGSize(width: width - Self.slack, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font, .kern: Theme.tracking(forSize: size)]
        )
        let line = font.ascender - font.descender + font.leading
        // A line's height is not a whole number of points, so a few hundredths
        // over is rounding and not another line.
        return max(1, Int((box.height / line - 0.05).rounded(.up)))
    }

    /// The space SwiftUI adds between two wrapped lines to make their pitch
    /// `pitch`: a font's own line height is a little less than the board's
    /// leading.
    static func spacing(size: CGFloat, weight: NSFont.Weight, pitch: CGFloat) -> CGFloat {
        let font = NSFont.systemFont(ofSize: size, weight: weight)
        return max(0, pitch - (font.ascender - font.descender + font.leading))
    }
}
