import SwiftUI
import WirdCore

/// Shown under the day card when a khatmah has fallen behind: the new numbers, said kindly, and
/// one way to make it lighter. The same card then says when it ends now, with its undo, for a few
/// seconds: `info` is nil once the delay has caught the plan up. (That was a second card, which faded
/// in through this one.) A frosted card with readable text and a real button (it was a dashed
/// see-through note with small text and a small blue link; the owner, 17 Dec 2026, on Home's bottom:
/// "needs work in terms of accessibility"). Never red.
struct CatchUpNote: View {
    @Environment(AppModel.self) private var model
    let info: CatchUp?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            let end = model.khatmahEnd
            if let info {
                Text(Copy.Home.catchUpTitle(info.perDay, until: end.map(model.hijriDayMonth) ?? ""))
                    .font(Typo.ui(14, .bold)).foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.inTurn)
            }
            if model.finishMovedAt != nil {
                FinishMovedLine().transition(.inTurn)
            } else if let info {
                Button {
                    withAnimation(.spring(response: 0.4).onceGone) { model.moveFinishAWeekLater() }
                    // The button goes with the press, and «تراجُع» stands in its place.
                    VoiceOver.say(model.finishMovedWords)
                } label: {
                    Text(Copy.Home.catchUpLighter(info.perDayIfExtended, until: end.map { model.hijriDayMonth($0.adding(days: 7)) } ?? ""))
                        .font(Typo.ui(14, .bold))
                        // As many lines as it needs: its end, the pages a day, is what is being chosen.
                        .fixedSize(horizontal: false, vertical: true)
                }
                .buttonStyle(SecondaryButtonStyle(height: 44, fullWidth: false))
                .transition(.inTurn)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .frosted(radius: Metrics.cardRadius)
    }
}

private extension AppModel {
    /// «موعد الختمة الآن ٧ شوّال».
    var finishMovedWords: String { Copy.Home.finishMoved(until: khatmahEnd.map(hijriDayMonth) ?? "") }
}

/// The finish as it stands now with its undo, for the few seconds after the tap.
private struct FinishMovedLine: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        LineWithButton {
            Text(model.finishMovedWords).font(Typo.ui(14, .bold)).foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
        } button: {
            Button(Copy.Circle.undo) {
                withAnimation(.spring(response: 0.4)) { model.undoFinishMove() }
                VoiceOver.say(model.finishMovedWords)
            }
            .buttonStyle(SecondaryButtonStyle(height: 44, fullWidth: false))
        }
    }
}

/// The whole reading plan, with a way back to any gaps after reaching the final page.
struct HomeKhatmahCard: View {
    @Environment(AppModel.self) private var model
    let showReader: () -> Void
    @State private var confirmingPaper = false

    var body: some View {
        if model.settings.scheduledGoal != nil {
            VStack(spacing: 16) {
                // The warm-up's pages don't carry into Ramadan's khatmah (startFreshRound), so before
                // it starts the card says when and where it begins instead of a juz count (r33).
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: Copy.Home.ramadanKhatmahTitle, trailing: nil)
                    Text(Copy.Home.ramadanKhatmahStarts).font(Typo.ui(14, .bold)).foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .panel(padding: 16)
                // A round still open before Ramadan keeps its way to finish the pages it skipped,
                // or confirm them read on paper: the scheduled card hid both, and 1 Ramadan starts
                // afresh, so this is its last chance to count (r34 #8).
                if let gap = openGap {
                    VStack(alignment: .leading, spacing: 0) {
                        SectionHeader(title: Copy.Home.khatmahTitle, trailing: nil)
                        gapActions(gap)
                    }
                    .panel(padding: 16)
                }
            }
        } else {
            plan
        }
    }

    /// The first page the open round skipped, unless the round is complete.
    private var openGap: Int? {
        WirdPlanner.khatmahProgress(for: model.state).isComplete ? nil : model.state.firstKhatmahGap
    }

    /// What's left of the round, the way back to it, and «قرأتُها ورقيًّا».
    @ViewBuilder private func gapActions(_ gap: Int) -> some View {
        Text(Copy.Home.khatmahRemaining(Quran.pageCount - model.state.khatmahPages.count))
            .font(Typo.bodyBold).foregroundStyle(Palette.ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 12)
        Button(Copy.Home.continueRemaining) {
            model.openPersonalReader(at: gap)
            showReader()
        }
        .buttonStyle(SecondaryButtonStyle(height: 44))
        Button(Copy.Home.readOnPaper) { confirmingPaper = true }
            .buttonStyle(QuietButtonStyle())
            .frame(maxWidth: .infinity)
            .confirmationDialog(Copy.Home.confirmPaperTitle, isPresented: $confirmingPaper,
                                titleVisibility: .visible) {
                Button(Copy.Home.confirmPaper) { model.confirmPaperReading() }
                Button(Copy.Common.cancel, role: .cancel) {}
            } message: {
                Text(Copy.Home.confirmPaperBody)
            }
    }

    private var plan: some View {
        let state = model.state
        let progress = WirdPlanner.khatmahProgress(for: state)
        // A finished plan says so alone; the next round's gap isn't this plan's (r28 #12).
        let gap = progress.isComplete ? nil : state.firstKhatmahGap
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader(title: Copy.Home.khatmahTitle, trailing: finishLine(complete: progress.isComplete))
                KhatmahBar(fraction: progress.fraction).padding(.top, 14)
                let count = Text(progress.isComplete ? Copy.Circle.completed : Copy.Home.juzRead(progress.juzRead, of: totalJuz))
                    .font(Typo.ui(14, .bold)).foregroundStyle(Palette.ink)
                Group {
                    // Not beside the way back to the khatmah's place: two suras to go on from said two things.
                    if !progress.isComplete && gap == nil && model.leftPlace == nil {
                        let sura = model.quran.headerSura(ofPage: state.nextPage)
                        let place = Text(Copy.Home.continueFrom(sura.name)).font(Typo.small).foregroundStyle(Palette.ink2)
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 12) {
                                count.fixedSize()
                                Spacer(minLength: 0)
                                place.fixedSize()
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                count
                                place
                            }
                            .fixedSize(horizontal: false, vertical: true)
                        }
                    } else {
                        count
                    }
                }
                .padding(.top, 10)
            }
            .accessibilityElement(children: .combine)
            if !progress.isComplete, ForecastRow.has(model) {
                DashedDivider().padding(.vertical, 12)
                ForecastRow()
            }
            // Where the reading was a day or two ago, before an older gap.
            if !progress.isComplete, let left = model.leftPlace {
                let sura = model.quran.headerSura(ofPage: left).name
                DashedDivider().padding(.vertical, 12)
                LineWithButton {
                    Text(Copy.Home.khatmahLeftAt(sura, left)).font(Typo.ui(14, .bold)).foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                } button: {
                    Button(Copy.Home.goBack) {
                        model.returnToLeftPlace()
                        showReader()
                    }
                    .buttonStyle(SecondaryButtonStyle(height: 44, fullWidth: false))
                    .accessibilityLabel(Copy.Reader.backTo(sura))
                }
            }
            if let gap { gapActions(gap) }
        }
        .panel(padding: 16)
    }

    private var totalJuz: Int {
        if case let .khatmah(count, _, _, _) = model.state.goal { return count * Quran.juzCount }
        return Quran.juzCount
    }

    private func finishLine(complete: Bool) -> String? {
        guard case let .khatmah(_, _, end, _) = model.state.goal, !complete, model.today <= end else { return nil }
        let finish = model.hijri.date(for: end)
        return Copy.Home.khatmahFinish(finish.day, month: ArabicDate.monthName(finish.month, genitive: true))
    }
}

/// One way into the Family tab. Keep the faces in the same order and leave inviting there.
/// Its title is the house's name, the Family tab's own title, so the card reads as the door to that
/// page rather than a copy of its «أهل البيت اليوم» card (and «اليوم» isn't said twice in a line).
struct HomeFamilyCard: View {
    let circle: ReadingCircle
    let myID: String
    var openFamily: () -> Void

    var body: some View {
        Button(action: openFamily) {
            VStack(alignment: .leading, spacing: 12) {
                let name = Text(circle.name).font(Typo.display(17)).foregroundStyle(Palette.ink)
                let count = Copy.Circle.todaySummary(circle).map {
                    Text($0).font(Typo.captionBold).foregroundStyle(Palette.ink2)
                }
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        name.fixedSize()
                        Spacer(minLength: 0)
                        if let count { count.fixedSize() }
                        Chevron()
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            name.fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                            Chevron()
                        }
                        if let count { count.fixedSize(horizontal: false, vertical: true) }
                    }
                }
                FacesRow(circle: circle, myID: myID, seats: 6) { EmptyView() }
            }
            .panel(padding: 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatPressStyle())
        // The house and how many have finished: every relative by name is on the page it opens.
        .accessibilityLabel(circle.name)
        .accessibilityValue(Copy.Circle.todaySummary(circle) ?? "")
    }
}
