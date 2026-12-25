import SwiftUI
import WirdCore

/// The top of the mushaf, the same card in both layouts: the sura and where you are in it, the index
/// and the settings, and one bar: today's reading (or, reading for the house, the part's pages). Under
/// the bar, its count, and the way to take back the last verse marked.
///
/// The verses had this card with the sura's own progress in it, a button and a second count under it;
/// the pages had no card at all (owner, 23 Dec 2026: "why did the green card on the top change to no
/// card?"). The one green card of the screen, in the deep green of a mushaf's cover, plain (owner, 24 Dec 2026: "the
/// card has to look unique"; a painted and a lit one, and colour behind it, were tried and were "over the top").
struct ReaderHeader: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppModel.self) private var model
    /// The verse being read, or the page's first.
    let at: VerseRef
    let night: Bool
    var openFamily: () -> Void = {}
    let openIndex: () -> Void
    let openSettings: () -> Void
    /// Set while there is a verse to take back.
    var undo: (() -> Void)?
    /// Changes when the page under the card was turned by a press: the button pressed went with its page, so
    /// VoiceOver comes up here, where the new page is named.
    var turned = 0
    /// Goes up when the day's reading is done (`ReadingFocus.dayDone`).
    var light = 0
    @AccessibilityFocusState private var atPlace: Bool
    /// Reading a part for the house, the card counts the part; the day done is said in its place for a moment.
    @State private var saysDayDone = false

    private let cream = Palette.onNight

    var body: some View {
        VStack(spacing: 8) {
            VStack(spacing: 9) {
                let index = tile("list.bullet", Copy.Reader.suraIndex, openIndex)
                let settings = tile("gearshape", Copy.Reader.settings, openSettings)
                ViewThatFits(in: .horizontal) {
                    if !typeSize.isAccessibilitySize {
                        HStack(spacing: 12) {
                            index
                            Spacer(minLength: 0)
                            place.fixedSize()
                            Spacer(minLength: 0)
                            settings
                        }
                    }
                    VStack(spacing: 4) {
                        HStack(spacing: 12) {
                            index
                            Spacer(minLength: 0)
                            settings
                        }
                        place
                    }
                }
                let count = self.count
                if let part = count.part { SlimProgress(value: part) }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        words(count.text, done: count.done).fixedSize()
                        Spacer(minLength: 8)
                        undoButton
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        words(count.text, done: count.done)
                        undoButton
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minHeight: 26)
            }
            .padding(.horizontal, 12).padding(.top, 10).padding(.bottom, 8)
            .frosted(radius: 26, tint: Palette.teal)
            .overlay { PassingLight(trigger: light).clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous)) }

            // The family part open here is no longer this reader's: said under the card, and the page
            // stays where it is (r36 #4).
            if let change = model.readerPartChange {
                FamilyPartNotice(change: change, ink: Palette.pageWords(night: night), openFamily: openFamily)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .animation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.85), value: model.pagesReadToday)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: undo == nil)
        .onChange(of: turned) { _, _ in VoiceOver.later { atPlace = true } }
        .onChange(of: light) { _, _ in saysDayDone = true }
        .task(id: saysDayDone) {
            guard saysDayDone else { return }
            try? await Task.sleep(for: .seconds(5))
            if !Task.isCancelled { withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) { saysDayDone = false } }
        }
    }

    private var place: some View {
        let quran = model.quran, page = quran.page(of: at)
        // The juz of the verse being read, not of its page's first verse: four juz begin mid-page.
        let line = model.readerPart.map { "\(Copy.Reader.familyPart($0.juz))\n\(Copy.Reader.page(page))" }
            ?? "\(Copy.Reader.juz(quran.juz(of: at)))، \(Copy.Reader.page(page))"
        return VStack(spacing: 2) {
            Text(Copy.Reader.sura(quran.sura(at.sura).name)).font(Typo.display(22)).foregroundStyle(cream)
            Text(line).font(Typo.captionBold).foregroundStyle(cream.opacity(0.9))
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityFocused($atPlace)
    }

    /// What the bar measures, and its words.
    private var count: (part: Double?, text: String, done: Bool) {
        if model.readerPart != nil {
            let pages = model.readerPages, read = pages.filter(model.isReaderPageRead).count
            let part = Double(read) / Double(max(1, pages.count))
            if saysDayDone, model.isWirdDone { return (part, Copy.Home.wirdDone, true) }
            return (part, Copy.Reader.partPages(read, pages.count), read == pages.count)
        }
        let target = model.shownTargetToday, read = model.pagesReadToday
        guard target > 0 else {
            return (nil, read > 0 ? Copy.Home.pagesToday(read) : (model.isPausedToday ? Copy.Home.restToday : Copy.Home.noWirdToday), false)
        }
        return (model.todayRecord.progress, model.isWirdDone ? Copy.Home.wirdDone : Copy.Reader.todayPages(read, target), model.isWirdDone)
    }

    private func words(_ text: String, done: Bool) -> some View {
        HStack(spacing: 5) {
            if done { Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)).accessibilityHidden(true) }
            Text(text).contentTransition(.numericText())
        }
        .font(Typo.captionBold).foregroundStyle(cream)
        .accessibilityElement(children: .combine)
        // Its numbers roll; another sentence comes once this one has gone.
        .takesTurns("\(done)" + text.filter { !$0.isNumber }, at: .leading)
    }

    @ViewBuilder private var undoButton: some View {
        if let undo {
            Button(action: undo) {
                Label(Copy.Reader.unmarkVerse, systemImage: "arrow.uturn.backward")
                    .font(Typo.captionBold).foregroundStyle(cream)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 30)
                    .background(cream.opacity(0.16), in: Capsule())
                    // 44 pt to press, 30 to see.
                    .contentShape(Rectangle().inset(by: -8))
            }
            .buttonStyle(FlatPressStyle())
            .transition(.opacity)
        }
    }

    /// Tools, not the screen's main action: a paler round of the card's own green. (Clear glass came out by day as two
    /// pale grey discs, the brightest things on the card.)
    private func tile(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(cream)
                .frame(width: 44, height: 44)
                .background(cream.opacity(0.14), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(FlatPressStyle())
        .accessibilityLabel(label)
    }
}

/// The family part open in the reader is no longer this reader's: one calm line saying why, and
/// one way back to the family. It takes the place of the progress line, so nothing else moves.
struct FamilyPartNotice: View {
    let change: AppModel.FamilyPartChange
    let ink: Color
    var openFamily: () -> Void

    var body: some View {
        let line = Text(change == .finished ? Copy.Reader.familyFinished : Copy.Reader.partMoved)
            .font(Typo.smallBold).foregroundStyle(ink)
        let back = Button(Copy.Reader.backToFamily, action: openFamily)
            .buttonStyle(SecondaryButtonStyle(height: 36, fullWidth: false))
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                line.fixedSize()
                Spacer(minLength: 8)
                back.fixedSize()
            }
            VStack(alignment: .leading, spacing: 8) {
                line.fixedSize(horizontal: false, vertical: true)
                back
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: 44)
    }
}
