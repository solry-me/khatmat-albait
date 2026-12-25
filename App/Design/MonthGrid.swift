import SwiftUI
import WirdCore

/// A Hijri month as a calendar: seven days a row from Sunday, as calendars in Saudi Arabia run, so
/// a day is found by its weekday. A day whose reading was completed is lit in pale gold, the light of
/// Last Ten's kept nights, and days in a row join into one band. Nothing else is filled, so only lit
/// days draw the eye and the month needs no legend. (It was a grid of six solid saffron squares, which looked like twenty
/// buttons and lined up with no week.)
struct MonthGrid: View {
    enum Mark { case done, quiet, paused }
    struct Day {
        let number: Int
        var mark: Mark = .quiet
        var today = false
        var later = false
        /// Today's reading so far, 0 to 1; nil on a day with no pages set (its ring is whole).
        var progress: Double?
        var label = ""
        var value = ""
    }

    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiate
    @ScaledMetric(relativeTo: .title) private var disc: CGFloat = 40
    /// The first day's weekday, 0 for Sunday.
    let firstWeekday: Int
    let days: [Day]

    /// The light itself, by day and at night, and the ink on it. Its pale gold is 1.4:1 on the white card, 3:1
    /// with Increase Contrast.
    static let lit = Color(light: 0xF5D793, dark: 0xF0D08C, firmLight: 0xBF8A1E, firmDark: 0xF0D08C)
    /// A day still to come: a step fainter than a past day's `ink2`, over 3:1 on the card.
    static let laterInk = Color(light: 0x72695F, dark: 0xA3A19C)

    var body: some View {
        let side = min(disc, 46)        // seven across: larger text shrinks to its disc instead
        // Whole weeks, each a row of seven, laid out by hand. A lazy grid took the weekday heads and
        // days 1 to 6 for the same cells (both counted from small numbers) and dropped a week.
        let cells: [Day?] = Array(repeating: nil, count: firstWeekday) + days
        VStack(spacing: 6) {
            HStack(spacing: 0) {
                ForEach(Copy.Record.weekdays, id: \.self) { letter in
                    Text(letter)
                        .font(Typo.caption).foregroundStyle(Palette.ink2)
                        .lineLimit(1).minimumScaleFactor(0.5)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.bottom, 2)
            .accessibilityHidden(true)
            ForEach(Array(stride(from: 0, to: cells.count, by: 7)), id: \.self) { start in
                HStack(spacing: 0) {
                    ForEach(start..<(start + 7), id: \.self) { i in
                        if i < cells.count, let day = cells[i] {
                            cell(day, side: side)
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(day.label)
                                .accessibilityValue(day.value)
                        } else {
                            Color.clear.frame(maxWidth: .infinity).frame(height: side).accessibilityHidden(true)
                        }
                    }
                }
                .background { bands(cells, from: start, side: side) }
            }
        }
    }

    /// Days read in a row are one band of light, drawn behind the week: a run is seen as a run, and
    /// a missed day as the gap in it. (Eleven separate discs said nothing about each other.)
    private func bands(_ cells: [Day?], from start: Int, side: CGFloat) -> some View {
        var runs: [ClosedRange<Int>] = []
        for i in start..<min(start + 7, cells.count) where cells[i]?.mark == .done {
            if let last = runs.last, last.upperBound == i - start - 1 {
                runs[runs.count - 1] = last.lowerBound...(i - start)
            } else {
                runs.append((i - start)...(i - start))
            }
        }
        return GeometryReader { g in
            let column = g.size.width / 7
            ForEach(runs, id: \.lowerBound) { run in
                Capsule().fill(Self.lit)
                    .frame(width: column * CGFloat(run.count - 1) + side, height: side)
                    // Sunday is the rightmost column.
                    .position(x: g.size.width - column * (CGFloat(run.lowerBound + run.upperBound) / 2 + 0.5),
                              y: g.size.height / 2)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private func cell(_ day: Day, side: CGFloat) -> some View {
        let done = day.mark == .done
        return Text(day.number.ar)
            .font(Typo.display(16))
            .lineLimit(1).minimumScaleFactor(0.5)
            .padding(.top, 3)       // Baloo sits high in its line box
            .foregroundStyle(done ? Palette.onAccent : (day.today ? Palette.ink : (day.later ? Self.laterInk : Palette.ink2)))
            .frame(width: side, height: side)
            .background { if day.mark == .paused { Circle().fill(Palette.well) } }
            // Today stands apart, even once it's lit, in a neutral ring, never a yellow one (owner, 18
            // Dec 2026). Until then the ring fills with today's pages, as the family's rings do.
            .overlay {
                if day.today {
                    let part = done ? 1 : day.progress.map { min($0, 0.95) } ?? 1
                    ZStack {
                        Circle().stroke(Palette.ink.opacity(part < 1 ? 0.18 : 0), lineWidth: 3)
                        Circle().trim(from: 0, to: part)
                            .stroke(done ? Palette.onAccent : Palette.ink, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                    .padding(1.5)
                }
            }
            // Without colour, a lit day also carries a check and a rest a pause mark.
            .overlay(alignment: .bottom) {
                if differentiate && day.mark != .quiet {
                    Image(systemName: done ? "checkmark" : "pause.fill")
                        .font(.system(size: 8, weight: .heavy))
                        .foregroundStyle(done ? Palette.onAccent : Palette.ink)
                        .padding(.bottom, 3)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity)
    }
}
