import SwiftUI
import WirdCore

/// The current prayer has its name in full ink. The header counts down to the next one.
struct PrayerStrip: View {
    @Environment(AppModel.self) private var model
    /// A prayer tapped before its time: asked first, since a stray tap used to log it (and drop
    /// its reminder). Logging early stays possible for those who join two prayers, as travellers do.
    @State private var early: PrayerSlot?
    @State private var showTimes = false

    private var title: String {
        // No pages to split today (a finished plan, a rest day): the prayers alone (r36 #8).
        guard model.settings.splitAfterPrayers, model.targetToday > 0,
              !model.isPausedToday else { return Copy.Home.prayersTitle }
        let selected = model.settings.readingSlots.intersection(PrayerSlot.obligatory)
        return selected.isEmpty || selected.count == PrayerSlot.obligatory.count
            ? Copy.Home.afterEachPrayer : Copy.Home.afterSelectedPrayers
    }

    var body: some View {
        let next = model.nextPrayer
        let split = model.livePrayerSplit
        // Pages under one prayer only, the one that matters now: «٣ صفحات» three times over was
        // noise (the owner's calm screens). VoiceOver still hears each prayer's own.
        let current = model.currentPrayer.flatMap { PrayerSlot.obligatory.firstIndex(of: $0) }
        let shown = current.flatMap { split[$0] > 0 ? $0 : nil } ?? split.firstIndex { $0 > 0 }
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: title,
                          trailing: next.map { "\(Copy.Prayer.name($0.slot)) بعد \(ArabicDate.countdown(from: model.now, to: $0.time))" },
                          hint: Copy.Prayer.timesTitle, action: { showTimes = true })
            PrayerChoices { i, slot, asRow in
                // Only a prayer whose time has come today: before Fajr, last night's Isha
                // isn't in today's row.
                let times = model.prayerDayTimes
                let isNow = model.currentPrayer == slot
                    && (times?.time(slot).map { $0 <= model.now } ?? false)
                PrayerStep(slot: slot,
                           time: times?.time(slot)?.clock(model.timeZone).arabicDigits ?? "–",
                           pages: split[i],
                           showsPages: i == shown,
                           prayed: model.prayersPrayed.contains(slot),
                           isNow: isNow, asRow: asRow) {
                    if model.isAheadOfTime(slot) { early = slot } else { model.togglePrayer(slot) }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: model.prayersPrayed)
        .sheet(isPresented: $showTimes) {
            PrayerTimesSheet().paperSheet()
        }
        .task {
            guard ScreenshotMode.screen?.hasPrefix("home-times") == true else { return }
            try? await Task.sleep(for: .milliseconds(1800))
            if !Task.isCancelled { showTimes = true }
        }
        .confirmationDialog(early.map { Copy.Home.earlyPrayerTitle($0) } ?? "",
                            isPresented: Binding(get: { early != nil }, set: { if !$0 { early = nil } }),
                            titleVisibility: .visible, presenting: early) { slot in
            Button(Copy.Home.earlyPrayerLog) { model.togglePrayer(slot) }
            Button(Copy.Common.cancel, role: .cancel) {}
        } message: { slot in
            if let body = Copy.Home.earlyPrayerBody(slot) { Text(body) }
        }
    }
}

struct PrayerStep: View {
    let slot: PrayerSlot
    /// Said by VoiceOver only: a time under all five was noise (the owner's calm screens), and the
    /// row's heading opens the day's times.
    let time: String
    let pages: Int
    /// Only the prayer that matters now says its pages (the row layout, at large text, says all).
    var showsPages = true
    let prayed: Bool
    let isNow: Bool
    /// iOS's Differentiate Without Color: a prayed prayer also shows a bare check by its name, not
    /// only its lit picture (r39 #14).
    @Environment(\.accessibilityDifferentiateWithoutColor) private var withoutColour
    let asRow: Bool
    let action: () -> Void

    var body: some View {
        Group {
            if asRow {
                Button(action: action) {
                    HStack(spacing: 8) {
                        PrayerRow(slot: slot, title: Copy.Prayer.name(slot), pages: pages,
                                  lit: prayed, titleColor: isNow ? Palette.ink : Palette.ink2)
                        // Beside words this large the lit picture is small, and its colour alone said prayed.
                        // The check's place is kept, so the pages stay in one column.
                        ListCheck(kind: .done, size: 20).opacity(prayed ? 1 : 0)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(FlatPressStyle())
            } else {
                column
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Copy.Home.prayerStep(Copy.Prayer.name(slot), time: time, pages: pages))
        // The prayer of now is only bold to the eye; VoiceOver says it.
        .accessibilityValue(prayed ? Copy.Home.prayed : (isNow ? Copy.Home.prayerNow : ""))
        .accessibilityHint(Copy.Home.prayerHint(prayed: prayed))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { action() }
    }

    private var column: some View {
        VStack(spacing: 6) {
            Button(action: action) {
                // The prayer's own sky, a small painting in the card. It lights up once prayed; a
                // prayer not prayed yet is faded, as onboarding shows a prayer not chosen. No ring and
                // no badge (owner, 17 Dec 2026: the corner tick and the yellow ring looked bad). The
                // prayer of now is the one with its name in full ink and its pages under it. The
                // glass rim stays clear over a faded sky: a pane waiting for its light.
                // Colour means prayed, and only that: the prayer of now stands out by how solid its
                // picture is, still grey (in half its colour, Asr looked prayed like the two before it).
                // Not as faint as the rest: at Isha the half-faded night sky took the card's own dark
                // and the one tile the screen is about looked empty (r41 #4).
                PrayerSky(slot: slot, side: 54)
                    .saturation(prayed ? 1 : 0.12)
                    .opacity(prayed ? 1 : (isNow ? 0.8 : 0.5))
                    .glassRim(radius: 16)
                    .animation(.easeInOut(duration: 0.5), value: prayed)
            }
            .buttonStyle(TileButtonStyle())
            // Each sits in a fifth of the card: at large text sizes the names ran into each other
            // and «٤ صفحات» broke mid-word (r62), so they shrink to fit on one line instead.
            HStack(spacing: 3) {
                if prayed && withoutColour {
                    Image(systemName: "checkmark").font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(Palette.palmDeep)
                }
                Text(Copy.Prayer.name(slot)).font(Typo.ui(12.5, isNow ? .bold : .medium))
                    .foregroundStyle(isNow ? Palette.ink : Palette.ink2)
                    .lineLimit(1).minimumScaleFactor(0.5)
            }
            if pages > 0 && showsPages {
                Text(Copy.Common.pages(pages)).font(Typo.smallBold).foregroundStyle(Palette.ink2)
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .transition(.inTurn)
            }
        }
        // The name and pages answer a tap too, as in setup and in the row layout: only the
        // picture did, and at Isha the pale name stood out more than the faded sky (r31).
        .contentShape(Rectangle())
        .onTapGesture(perform: action)
    }
}

/// The five prayers side by side, or in rows at accessibility sizes.
private struct PrayerChoices<Choice: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @ViewBuilder var choice: (Int, PrayerSlot, Bool) -> Choice

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 12) { prayers(asRows: true) }
        } else {
            HStack(alignment: .top, spacing: 0) { prayers(asRows: false) }
        }
    }

    private func prayers(asRows: Bool) -> some View {
        ForEach(Array(PrayerSlot.obligatory.enumerated()), id: \.element) { i, slot in
            choice(i, slot, asRows).frame(maxWidth: .infinity)
        }
    }
}

/// A prayer as a row. The sky stays beside the words when the page count needs its own line.
private struct PrayerRow: View {
    let slot: PrayerSlot
    let title: String
    let pages: Int
    let lit: Bool
    let titleColor: Color

    private var labels: some View { Text(title).font(Typo.bodyBold).foregroundStyle(titleColor) }

    var body: some View {
        HStack(spacing: 12) {
            PrayerSky(slot: slot, side: 34)
                .saturation(lit ? 1 : 0.25)
                .opacity(lit ? 1 : 0.5)
                .glassRim(radius: 10)
                .accessibilityHidden(true)
            if pages > 0 {
                let count = Text(Copy.Common.pages(pages)).font(Typo.display(15)).foregroundStyle(Palette.ink)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        labels.fixedSize()
                        Spacer(minLength: 0)
                        count.fixedSize()
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        labels
                        count
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                labels.fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
