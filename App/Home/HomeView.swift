import SwiftUI
import WirdCore

struct HomeView: View {
    @Environment(AppModel.self) private var model
    var openReader: () -> Void
    var openSettings: () -> Void
    @State private var showLastTen = false
    @State private var showRecord = false
    @State private var showPause = false

    @Environment(\.colorScheme) private var systemScheme

    var body: some View {
        let moment = model.skyMoment(system: systemScheme)
        let phase = moment.phase
        NavigationStack {
            GeometryReader { geo in
                ScrollView {
                    VStack(spacing: 0) {
                        // The house in the light of the real hour, edge to edge behind the status bar
                        // and the date. It blends through the five prayer frames as the day goes on.
                        ZStack(alignment: .top) {
                            HouseScene(moment: moment)
                                .frame(height: geo.safeAreaInsets.top + HouseScene.height(width: geo.size.width))
                            header(dark: moment.dominant.isDark)
                                .padding(.top, geo.safeAreaInsets.top + 6)
                                .padding(.horizontal, Metrics.gutter)
                        }
                        VStack(spacing: 16) {
                            DayCard(openReader: openReader)
                            // After Sukoon's pray button: a pause for the prayer whose time it is.
                            Button { showPause = true } label: {
                                Label(model.settings.activePause != nil ? Copy.Pause.running : Copy.Pause.button(model.currentPrayer),
                                      systemImage: model.settings.activePause != nil ? "hourglass" : "hands.and.sparkles.fill")
                            }
                            .buttonStyle(PrimaryButtonStyle())
                            if model.season.isLastTenNights {
                                LastTenCard { showLastTen = true }.padding(.top, 12)
                            }
                            switch model.season {
                            case .eid, .shawwal: ShawwalCard().padding(.top, 12)
                            default: EmptyView()
                            }
                        }
                        .padding(.top, -HouseScene.overlap)
                        .padding(.horizontal, Metrics.gutter)
                        .padding(.bottom, 24)
                    }
                }
                .ignoresSafeArea(edges: .top)
                .scrollIndicators(.hidden)
            }
            .background(phase.page.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showLastTen) { LastTenView().paperSheet(Palette.night) }
            .sheet(isPresented: $showRecord) { RecordView().presentationDetents([.large]).paperSheet() }
            .fullScreenCover(isPresented: $showPause) { PrayerPauseFlow() }
            .onAppear {
                if ScreenshotMode.screen == "lastten" { showLastTen = true }
                if ScreenshotMode.screen?.hasPrefix("record") == true { showRecord = true }
                if ScreenshotMode.screen?.hasPrefix("pause") == true { showPause = true }
            }
        }
        // After Maghrib (and at dawn) the whole Today screen turns to its night theme.
        .environment(\.colorScheme, phase.isDark ? .dark : .light)
        .animation(.easeInOut(duration: 1.2), value: phase)
    }

    /// The date over the sky, with the streak and settings. Its ink follows the sky behind it.
    private func header(dark: Bool) -> some View {
        HStack(alignment: .center) {
            Text(ArabicDate.weekdayAndHijri(model.hijriToday, gregorian: model.now, tz: model.timeZone))
                .font(Typo.display(24))
                .foregroundStyle(Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .shadow(color: (dark ? Color.black : Color.white).opacity(0.35), radius: 6)
            Spacer()
            // Two coloured tiles, after Sukoon's settings button: solid colour, hard edge, bold glyph.
            HStack(spacing: 10) {
                StreakTile(days: model.streak) { showRecord = true }
                HeaderTile(color: Palette.brick, action: openSettings) {
                    Image(systemName: "gearshape.fill").font(.system(size: 20, weight: .bold))
                }
                .accessibilityLabel(Copy.Settings.title)
            }
        }
        .environment(\.colorScheme, dark ? .dark : .light)
    }
}

/// The day in one card, like a page of a planner: the five prayers, then today's reading.
/// Tapping the reading line opens the mushaf where you stopped.
struct DayCard: View {
    @Environment(AppModel.self) private var model
    var openReader: () -> Void

    var body: some View {
        let done = model.isWirdDone
        VStack(alignment: .leading, spacing: 16) {
            seasonBadge
            PrayerStrip()
            Line()
                .stroke(Palette.ink3.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [5, 5]))
                .frame(height: 1)
            Button(action: openReader) {
                HStack(spacing: 12) {
                    Image(systemName: done ? "checkmark" : "book.closed.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Palette.ink)
                        .frame(width: 42, height: 42)
                        .background(done ? Palette.palmSoft : Palette.paper, in: Circle())
                        .overlay(Circle().stroke(Palette.edge, lineWidth: 2))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(done ? Copy.Home.wirdDone : Copy.Home.wirdLabel)
                            .font(Typo.bodyBold).foregroundStyle(Palette.ink)
                        // With the lock on, the apps open with the last page.
                        Text(done ? Copy.Home.pagesToday(model.pagesReadToday)
                                  : Copy.Home.pagesLeft(model.pagesLeftToday)
                                    + (FeatureFlags.lock && model.settings.lockEnabled ? Copy.Home.andAppsOpen : ""))
                            .font(Typo.caption).foregroundStyle(Palette.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    // A count, not a button: flat, no outline.
                    Text(Copy.Home.progress(model.pagesReadToday, model.targetToday))
                        .font(Typo.display(16))
                        .foregroundStyle(done ? Palette.ink : Palette.onSaffronSoft)
                        .padding(.horizontal, 12)
                        .frame(height: 34)
                        .background(done ? Palette.palmSoft : Palette.saffronSoft, in: Capsule())
                        .fixedSize()
                    Image(systemName: "chevron.left")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Palette.ink3)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(Copy.Home.continueReading)
            if !done, let catchUp = model.catchUp {
                CatchUpNote(info: catchUp)
            }
        }
        .sticker(padding: 18, radius: Metrics.heroRadius, lift: 4)
    }

    /// Only on days that are different: before Ramadan, the odd last-ten nights, and Eid.
    @ViewBuilder private var seasonBadge: some View {
        switch model.season {
        case let .ramadan(_, _, tonight?) where model.season.isOddLastTenNight:
            Badge(text: "\(Copy.Season.night(tonight))، \(Copy.Season.maybeQadr)", icon: "moon.stars.fill")
        case let .preRamadan(daysLeft):
            Badge(text: Copy.Season.preRamadan(daysLeft), icon: "moon.stars.fill")
        case .eid:
            Badge(text: "\(Copy.Season.eid(1))، \(Copy.Season.eidBody)", fill: Palette.palmSoft, textColor: Palette.ink, icon: "sparkles")
        default:
            EmptyView()
        }
    }
}

/// Shown in the day card when a khatmah has fallen behind: the new numbers, said kindly, and
/// one way to make it lighter. Never red, never a warning.
struct CatchUpNote: View {
    @Environment(AppModel.self) private var model
    let info: CatchUp

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Copy.Home.catchUpTitle(info.perDay, info.daysLeft))
                .font(Typo.captionBold).foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Button(Copy.Home.catchUpLighter(info.perDayIfExtended)) {
                withAnimation(.spring(response: 0.4)) { model.moveFinishAWeekLater() }
            }
            .font(Typo.smallBold)
            .foregroundStyle(Palette.blue)
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Palette.saffronSoft, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// Outlined progress bar with a saffron fill.
struct ChunkyProgress: View {
    var value: Double
    var fill: Color = Palette.saffron

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.paper)
                Capsule().fill(fill)
                    .frame(width: max(value > 0 ? 14 : 0, geo.size.width * min(1, value)))
            }
            .overlay(Capsule().stroke(Palette.edge, lineWidth: 2))
        }
        .frame(height: 14)
        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: value)
        .accessibilityElement()
        .accessibilityLabel(Copy.Home.wirdLabel)
        .accessibilityValue("\(Int(value * 100))٪")
    }
}

/// «بعد كل صلاة»: the five prayer minis joined by a dashed path. Tapping one logs the prayer.
/// Only the next prayer says anything more: how many pages to read after it.
struct PrayerStrip: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let next = model.nextPrayer
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: model.settings.splitAfterPrayers ? Copy.Home.afterEachPrayer : Copy.Home.prayersTitle,
                          trailing: next.map { "\(Copy.Prayer.name($0.slot)) بعد \(ArabicDate.countdown(from: model.now, to: $0.time))" })
            ZStack(alignment: .top) {
                Line()
                    .stroke(Palette.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                    .frame(height: 1)
                    .padding(.horizontal, 30)
                    .padding(.top, 28)
                HStack(alignment: .top, spacing: 0) {
                    ForEach(Array(PrayerSlot.obligatory.enumerated()), id: \.element) { i, slot in
                        // After Isha the next prayer is tomorrow's Fajr: nothing in today's row is "next".
                        let isNext = next?.slot == slot && model.prayerTimes?.time(slot) == next?.time
                        let pages = model.settings.splitAfterPrayers && !model.isWirdDone ? model.prayerSplit[i] : 0
                        PrayerStep(slot: slot,
                                   time: model.prayerTimes?.time(slot)?.clock(model.timeZone).arabicDigits ?? "–",
                                   pages: pages,
                                   prayed: model.todayRecord.prayers.contains(slot),
                                   isNext: isNext) {
                            model.togglePrayer(slot)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: model.todayRecord.prayers)
    }
}

private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return p
    }
}

struct PrayerStep: View {
    let slot: PrayerSlot
    let time: String
    let pages: Int
    let prayed: Bool
    let isNext: Bool
    let action: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            Button(action: action) {
                // Same edge as every card and button in the app: a 2 pt ink outline on a hard ink
                // edge (StepButtonStyle). The next prayer gets the saffron ring used for "now".
                let tile = RoundedRectangle(cornerRadius: 16, style: .continuous)
                PrayerSky(slot: slot, side: 54)
                    .clipShape(tile)
                    .overlay(tile.strokeBorder(Palette.edge, lineWidth: 2))
                    .background {
                        if isNext {
                            let ring = RoundedRectangle(cornerRadius: 21, style: .continuous)
                            ring.strokeBorder(Palette.edge, lineWidth: 6)
                                .overlay(ring.inset(by: 1.5).strokeBorder(Palette.saffron, lineWidth: 3))
                                .padding(-5)
                        }
                    }
                    .overlay(alignment: .topLeading) {
                        if prayed {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .heavy))
                                .foregroundStyle(.white)
                                .frame(width: 22, height: 22)
                                .background(Palette.palm, in: Circle())
                                .overlay(Circle().stroke(Palette.palm.edgeShade, lineWidth: 2))
                                .offset(x: -7, y: -7)
                        }
                    }
            }
            .buttonStyle(StepButtonStyle())
            Text(Copy.Prayer.name(slot)).font(Typo.ui(12.5, .bold)).foregroundStyle(Palette.ink)
            if isNext && pages > 0 {
                Text(Copy.Common.pages(pages)).font(Typo.smallBold).foregroundStyle(Palette.ink2)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Copy.Prayer.name(slot)) \(time)\(pages > 0 ? "، \(Copy.Common.pages(pages)) بعدها" : "")")
        .accessibilityValue(prayed ? "صُلّيت" : "")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { action() }
    }
}
