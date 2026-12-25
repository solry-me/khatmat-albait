import SwiftUI
import WirdCore

extension ReadingCircle {
    /// A khatmah was finished here and nothing of the next has been read.
    var hasJustFinished: Bool { juzDoneCount == 0 && khatmahsCompleted > 0 }
}

/// The shared khatmah, a display: its name and dedication, one bar of how much is read, and under it
/// how many parts are read and which are yours. (Thirty pills, yours outlined in saffron, were too
/// many marks to read: the owner, 17 Dec 2026. Who holds which part is in the details.)
struct KhatmahCard: View {
    let circle: ReadingCircle
    let myID: String
    /// Just finished: on to the next one, at your first part of it.
    var begin: (() -> Void)?

    var body: some View {
        // A round starts over the moment the server accepts its last part (set_juz_done), so
        // finishing showed an empty bar and «قُرئ ٠ من ٣٠ جزءًا». Until the next round's first part
        // is read, the card keeps the khatmah just finished: a full bar and «تمّت الختمة». Thirty
        // read here but not yet accepted is only a count: the server may still refuse the last
        // tick, and a finish is never announced before it agrees (r37 #3).
        let finished = circle.hasJustFinished
        VStack(alignment: .leading, spacing: 0) {
            Text(Copy.Circle.khatmahTitle).font(Typo.display(19)).foregroundStyle(Palette.ink)
                .accessibilityAddTraits(.isHeader)
            if let d = circle.dedication, !d.isEmpty {
                Text(d).font(Typo.caption).foregroundStyle(Palette.inkSoft).padding(.top, 2)
            }
            JuzBar(circle: circle, showsFinished: finished).padding(.top, 14)
            let summary = Text(finished ? Copy.Circle.completed : Copy.Circle.juzReadSummary(circle.juzDoneCount))
                .font(Typo.ui(14, .bold)).foregroundStyle(Palette.ink)
            let mine = circle.khatmah.filter { $0.memberID == myID }.map(\.juz).sorted()
            let parts = Text(Copy.Circle.myParts(mine)).font(Typo.small).foregroundStyle(Palette.inkSoft)
            // Just finished, the line's other end goes on to the next khatmah instead of naming your parts in it: the
            // floating button sends the news.
            let next = Group {
                if let begin {
                    Button(Copy.Circle.newKhatmah, action: begin)
                        .buttonStyle(SecondaryButtonStyle(height: 44, fullWidth: false))
                        .accessibilityLabel(Copy.Reader.newKhatmah)
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    summary.fixedSize()
                    if finished || !mine.isEmpty { Spacer(minLength: 0) }
                    if finished { next.fixedSize() } else if !mine.isEmpty { parts.fixedSize() }
                }
                VStack(alignment: .leading, spacing: finished ? 10 : 4) {
                    summary
                    if finished { next } else if !mine.isEmpty { parts }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 10)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel(padding: 16)
    }
}

/// The family's khatmah as the shared bar. Silent: the words under it say the count (it was read twice).
struct JuzBar: View {
    let circle: ReadingCircle
    /// The family tab keeps a just-finished khatmah full until the next round has a part read.
    var showsFinished = false

    var body: some View {
        KhatmahBar(fraction: showsFinished ? 1 : Double(circle.juzDoneCount) / Double(Quran.juzCount))
            .accessibilityHidden(true)
    }
}
