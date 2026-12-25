import SwiftUI
import WirdCore

/// How much, asked once: the pages after each prayer. The day's total and what it comes to answer every tap.
/// (A step before this asked for the total by itself; owner, 23 Dec 2026: "making the user pick how much pages
/// they wanna read then asking how much they wanna do per prays is just a bit redundant".) In Ramadan and
/// just before it the total starts at one khatmah; when it comes to a whole number of them, that is the goal,
/// with its finish day; any other number is a daily one.
struct PlanStep: View {
    @Environment(AppModel.self) private var model
    @Binding var choice: GoalChoice
    /// Family or invited: say this is one's own reading, apart from the house's shared khatmah.
    var forFamily = false
    var next: () -> Void

    private func pages(khatmahs n: Int) -> Int? {
        model.ramadanWindow.map { w in
            WirdPlanner.target(for: .khatmah(count: n, start: w.start, end: w.end), on: w.start, pagesReadBefore: 0)
        }
    }

    private var pages: Int {
        switch choice {
        case .daily(let p): return p
        case .khatmahs(let n): return pages(khatmahs: n) ?? 5
        }
    }

    private var leadsTo: String {
        if case .khatmahs(let n) = choice { return Copy.Onboarding.khatmahsInRamadan(n) }
        return Copy.Onboarding.khatmahEvery(pages)
    }

    private var beforeRamadan: Bool { model.ramadanWindow.map { model.today < $0.start } ?? false }
    private var isKhatmah: Bool { if case .khatmahs = choice { return true } else { return false } }

    var body: some View {
        let split = WirdPlanner.prayerSplit(pages, over: model.settings.readingSlots, shares: model.settings.shares)
        StepScaffold(title: Copy.Onboarding.planTitle, subtitle: forFamily ? Copy.Onboarding.goalSubtitleFamily : nil,
                     primary: Copy.Common.next, onPrimary: next) {
            VStack(spacing: 18) {
                DayTotal(pages: pages, line: leadsTo)
                PagesPerPrayer(split: split, keepsTotal: false) { new in
                    model.settings.setPages(new)
                    let total = new.reduce(0, +)
                    choice = model.ramadanKhatmahChoices.first { pages(khatmahs: $0) == total }.map(GoalChoice.khatmahs) ?? .daily(total)
                }
                // A khatmah chosen before Ramadan: these pages start on 1 Ramadan, and until then it's the warm-up. For
                // any other number the note's room is kept: + and − moved under the finger as it came and went.
                if beforeRamadan {
                    NoteLine(text: Copy.Onboarding.planRamadanNote, size: 14, color: Palette.inkSoft)
                        .opacity(isKhatmah ? 1 : 0).accessibilityHidden(!isKhatmah)
                }
            }
        }
    }
}

/// Surat al-ʿAsr, one ayah per card (Tanzil text, verbatim): the mushaf's own card and its own swipe. Three
/// short bars count the verses as they go; at three, that is all there is to it. (The house used to appear
/// here with its door open: a picture for its own sake; owner, 23 Dec 2026.)
struct TryItStep: View {
    var next: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @AppStorage(VerseCard.learnedKey) private var marked = 0
    /// In the order they were read.
    @State private var read: [Int] = []
    @State private var focus = 1
    /// The verse just brought back.
    @State private var returning: Int?
    /// The verse VoiceOver goes on to once the one it was on has left, as in the mushaf; 0 at the end.
    @AccessibilityFocusState private var heard: Int?

    private let sura = 103

    var body: some View {
        let quran = model.quran
        let count = quran.sura(sura).ayas
        let done = read.count == count
        StepScaffold(title: Copy.Onboarding.tryTitle, spokenTitle: Copy.Onboarding.tryTitleSpoken,
                     primary: Copy.Common.next, primaryDisabled: !done,
                     // Never a compulsory puzzle: the trial can be passed over.
                     secondary: Copy.Common.skip, onPrimary: next, onSecondary: done ? nil : next,
                     fromTop: true) {
            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    ForEach(0..<count, id: \.self) { i in
                        Capsule().fill(i < read.count ? Palette.palmDeep : Palette.ink.opacity(0.16))
                            .frame(width: 54, height: 7)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.top, -8).padding(.bottom, 14)
                .accessibilityHidden(true)
                if !done, let basmala = quran.displayParts(VerseRef(sura, 1)).basmala {
                    Text(basmala).font(Typo.quran(24)).foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.inTurn)
                }
                if done {
                    VStack(spacing: 18) {
                        Image(systemName: "checkmark").font(.system(size: 50, weight: .heavy))
                            .foregroundStyle(Palette.onAccent)
                            .frame(width: 116, height: 116)
                            .background(Palette.palm, in: Circle())
                            .accessibilityHidden(true)
                        Text(Copy.Onboarding.tryDone).font(Typo.display(27)).foregroundStyle(Palette.ink)
                            .accessibilityFocused($heard, equals: 0)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 70)
                    // It stands where the basmala and the last verse's place were: once they have gone.
                    .transition(reduceMotion ? .inTurn : .inTurn.combined(with: .scale(scale: 0.7)))
                } else {
                    if let last = read.last {
                        BackSlot(name: Copy.Reader.aya(last, of: nil), label: Copy.Reader.unmarkAya(last), night: scheme == .dark) {
                            withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.86)) {
                                returning = last
                                read.removeLast()
                                focus = last
                            }
                            VoiceOver.later { heard = last }
                        }
                        .transition(.inTurn)
                    }
                    ForEach(1...count, id: \.self) { aya in
                        if !read.contains(aya) {
                            let mark = {
                                withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.86)) {
                                    returning = nil
                                    if !read.contains(aya) { read.append(aya) }
                                    focus = (1...count).first { !read.contains($0) } ?? count
                                }
                                marked += 1
                                VoiceOver.later { heard = read.count == count ? 0 : focus }
                            }
                            VerseCard(ref: VerseRef(sura, aya), text: quran.displayParts(VerseRef(sura, aya)).body,
                                      current: focus == aya, night: scheme == .dark, fontSize: 25,
                                      teaches: focus == aya && read.isEmpty, saysHow: false, returns: returning == aya,
                                      select: {
                                          withAnimation(reduceMotion ? nil : .easeOut(duration: 0.3)) { focus = aya }
                                          VoiceOver.later { heard = aya }
                                      },
                                      markRead: focus == aya ? mark : nil)
                                .accessibilityFocused($heard, equals: aya)
                                // Brought back, it slides in whole, over the ones that make room for it.
                                .zIndex(focus == aya ? 1 : 0)
                                .transition(.asymmetric(insertion: .identity, removal: .inTurn))
                        }
                    }
                }
            }
            .sensoryFeedback(.success, trigger: done) { _, now in now }
        }
    }
}
