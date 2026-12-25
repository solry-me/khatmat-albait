import SwiftUI
import WirdCore

/// The day in one card, like a page of a planner: the five prayers, then today's reading.
/// Tapping the reading line opens the mushaf where you stopped.
struct DayCard: View {
    @Environment(AppModel.self) private var model
    var openReader: () -> Void
    var openLastTen: () -> Void
    /// Where the Last Ten sheet grows from (the line at the top of the card).
    let zoom: Namespace.ID
    /// «إكمال ختمة رمضان», from the leftover row on Eid and Shawwal days.
    @State private var showFinish = false
    @State private var finish: (() -> Void)?

    /// Days that are different get a line at the top of the card (see `seasonLine`); the house
    /// above gives up `HouseScene.seasonLineRoom` for it, so the pray button stays above the tray.
    static func hasSeasonLine(_ season: Season, awaitsEidMoon: Bool, ramadanLeftover: Bool = false) -> Bool {
        switch season {
        case .preRamadan, .eid: return true
        // Later in Shawwal, only Ramadan's leftover row (r36 #7).
        case .shawwal: return ramadanLeftover
        default: return season.isLastTenNights || awaitsEidMoon
        }
    }

    var body: some View {
        // A day with no pages set is neither unfinished nor done: it says so, with no count.
        let none = model.targetToday == 0
        let paused = model.isPausedToday
        let done = model.isWirdDone && !none
        // The plan is a finished khatmah: say so, and offer a light wird to keep the habit (r33).
        let finished = none && !paused && model.state.isKhatmahGoalFinished
        VStack(alignment: .leading, spacing: 14) {
            seasonLine
            PrayerStrip()
            DashedDivider()
            Button(action: openReader) {
                HStack(spacing: 12) {
                    // The mushaf in its well; once done the well fills palm, as a deed's tile does.
                    Image(systemName: "book.closed.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(done && !paused ? Palette.onAccent : Palette.ink)
                        .frame(width: 42, height: 42)
                        .background(done && !paused ? Palette.palm : Palette.well, in: Circle())
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        // A paused day has no goal on screen: never «اكتملت قراءة اليوم» over «اليوم
                        // استراحة» (r34).
                        Text(done && !paused ? Copy.Home.wirdDone : Copy.Home.wirdLabel)
                            .font(Typo.bodyBold).foregroundStyle(Palette.ink)
                        // Only while the lock really holds apps: they open with the last page.
                        Text(paused ? Copy.Home.pausedToday
                             : finished ? Copy.Home.khatmahDoneLight
                             : none ? Copy.Home.noWirdToday
                             : done ? Copy.Home.pagesToday(model.pagesReadToday)
                             : model.runAtRisk != nil ? Copy.Home.keepsRun(model.pagesLeftToday, model.streak)
                                  : Copy.Home.pagesLeft(model.pagesLeftToday)
                                    // Behind: say the count includes catching up (the note under the
                                    // button has the details), before the apps line.
                                    + (model.catchUp != nil ? Copy.Home.withCatchUp
                                       : (FeatureFlags.lock && model.lock.shieldsUp ? Copy.Home.andAppsOpen : "")))
                            .font(Typo.caption).foregroundStyle(Palette.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    // No «١٢ من ٢١» badge beside it: «باقي ٩ صفحات» already says it, and the badge
                    // pushed the line onto two and the pray button into the tray's fade.
                    Spacer(minLength: 8)
                    Chevron()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(none || paused ? "" : Copy.Home.progress(model.pagesReadToday, model.targetToday))
            .accessibilityHint(Copy.Home.continueReading)
            if finished && model.homeAction != .lightWird {
                // While a prayer is due the big button is its pause, so the light wird waits here.
                Button(Copy.Home.lightWird) {
                    withAnimation(.spring(response: 0.4).onceGone) { model.startLightWird() }
                }
                .buttonStyle(SecondaryButtonStyle(height: 44, fullWidth: false))
                .transition(.inTurn)
            }
        }
        .sticker(radius: Metrics.heroRadius)
        // The sighting just chosen: its button goes, and the result stands in its place.
        .speaks(model.moonChangedAt == nil ? nil : model.eidMoonLength.map(moonResult))
        .sheet(isPresented: $showFinish, onDismiss: {
            guard let chosen = finish else { return }
            finish = nil
            withAnimation(.spring(response: 0.4).onceGone, chosen)      // the line that opened it goes
        }) {
            FinishRamadanSheet { finish = $0 }.presentationDetents([.medium, .large]).paperSheet()
        }
        .task {
            // "eid-finish", "eid-finish-two", "shawwal-finish": the sheet open over Home.
            guard let screen = ScreenshotMode.screen, screen.hasSuffix("-finish") || screen.hasSuffix("-finish-two") else { return }
            try? await Task.sleep(for: .milliseconds(1800))
            if !Task.isCancelled, model.ramadanLeftover != nil { showFinish = true }
        }
    }

    /// The sighting's result: «غدًا» in the evening, «اليوم» once midnight has turned the date (r37 #5).
    private func moonResult(_ length: Int) -> String {
        let pastMidnight = model.civilToday != model.nightDay
        if length == 30 { return pastMidnight ? Copy.Season.ramadanToday : Copy.Season.ramadanTomorrow }
        return pastMidnight ? Copy.Season.eidToday : Copy.Season.eidTomorrow
    }

    /// Only on days that are different: before Ramadan, the last ten nights, the 29th evening and Eid. In the
    /// last ten it is the way into the nights' page, so it is a glass pill with a chevron; the others only say
    /// what day it is.
    @ViewBuilder private var seasonLine: some View {
        // Keep the trail accessible on night 30, alongside the quieter sighting action.
        if case let .ramadan(_, _, tonight?) = model.season, model.season.isLastTenNights {
            LastTenButton(text: model.season.isOddLastTenNight
                          ? "\(Copy.Season.night(tonight))، \(Copy.Season.maybeQadr)"
                          : Copy.Season.lastTenNight(tonight),
                          action: openLastTen)
            .zoomSource("lastten", in: zoom)
        }

        if let length = model.eidMoonLength {
            let justChosen = model.moonChangedAt != nil
            if justChosen || model.eidMoonChosen {
                // The result, not the opposite sighting (r36): to take back at once, or to change later.
                LineWithButton {
                    NoteLine(text: moonResult(length), size: 14, align: .leading)
                } button: {
                    Group {
                        if justChosen {
                            Button(Copy.Circle.undo, action: model.changeEidMoon)
                        } else {
                            Button(Copy.Season.moonChange, action: model.clearEidMoonChoice)
                                .accessibilityLabel(Copy.Season.moonChangeLabel)
                        }
                    }
                    .buttonStyle(SecondaryButtonStyle(height: 44, fullWidth: false))
                }
            } else {
                // The choice is a glass capsule like the day card's other small actions: as quiet
                // text it read as a bold label under the line (r35).
                VStack(alignment: .leading, spacing: 8) {
                    NoteLine(text: length == 29 ? Copy.Season.eidMoon : Copy.Season.possibleEid,
                             size: 14, align: .leading)
                    Button(length == 29 ? Copy.Season.moonNotSeen : Copy.Season.moonSeen, action: model.changeEidMoon)
                        .buttonStyle(SecondaryButtonStyle(height: 44, fullWidth: false))
                        .multilineTextAlignment(.leading)
                }
            }
        } else if case let .preRamadan(daysLeft) = model.season {
            NoteLine(text: Copy.Season.preRamadan(daysLeft), size: 14, align: .leading)
        } else if case .eid = model.season {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(Copy.Season.eid(1)).font(Typo.display(26)).foregroundStyle(Palette.ink)
                        .accessibilityAddTraits(.isHeader)
                    NoteLine(text: Copy.Season.eidBody, size: 14, align: .leading)
                }
                leftoverRow
            }
        } else if case .shawwal = model.season {
            leftoverRow
        }
    }

    /// Ramadan's khatmah unfinished past its day: what's left, as the way into its two finishes
    /// («إكمال ختمة رمضان»). From Eid through Shawwal, so a family that skipped Eid finds it on
    /// the 4th; gone once a new finish day is accepted (r36 #7).
    @ViewBuilder private var leftoverRow: some View {
        if let left = model.ramadanLeftover {
            SeasonLineButton(text: Copy.Home.ramadanLeftover(left, rounds: model.khatmahRounds),
                             hint: Copy.Shawwal.finishRamadanTitle) { showFinish = true }
                .transition(.inTurn)
        }
    }
}
