import SwiftUI
import WirdCore

struct HomeView: View {
    @Environment(AppModel.self) private var model
    var openReader: () -> Void
    var openCircle: () -> Void
    @State private var showLastTen = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    seasonStrip.padding(.top, 14)
                    WirdHero(openReader: openReader).padding(.top, 14)
                    if model.season.isLastTenNights {
                        LastTenCard { showLastTen = true }.padding(.top, 14)
                    }
                    if case .shawwal = model.season {
                        ShawwalCard().padding(.top, 14)
                    }
                    if case .eid = model.season {
                        ShawwalCard().padding(.top, 14)
                    }
                    PrayerStrip().padding(.top, 22)
                    CircleSummaryCard(open: openCircle).padding(.top, 22)
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.bottom, 24)
            }
            .background(Palette.paper.ignoresSafeArea())
            .scrollIndicators(.hidden)
            .sheet(isPresented: $showLastTen) { LastTenView() }
            .onAppear { if ScreenshotMode.screen == "lastten" { showLastTen = true } }
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(ArabicDate.weekdayAndHijri(model.hijriToday, gregorian: model.now, tz: model.timeZone))
                    .font(Typo.display(23))
                    .foregroundStyle(Palette.ink)
                Text("\(ArabicDate.gregorian(model.now, tz: model.timeZone)) · \(model.settings.effectiveLocation.cityName ?? "")")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.ink2)
            }
            Spacer()
            StreakChip(days: model.streak)
        }
        .padding(.top, 8)
    }

    @ViewBuilder private var seasonStrip: some View {
        switch model.season {
        case let .ramadan(day, length, tonight):
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(model.season.isLastTenNights ? Copy.Season.lastTen : Copy.Season.ramadanDay(day, length))
                        .font(Typo.captionBold).foregroundStyle(Palette.ink2)
                    Spacer()
                    if model.season.isOddLastTenNight, let tonight {
                        Text("\(Copy.Season.night(tonight)) · \(Copy.Season.maybeQadr)")
                            .font(Typo.captionBold).foregroundStyle(Palette.dawn)
                    }
                }
                BeadBar(total: length, filled: day - 1, current: day)
            }
        case let .preRamadan(daysLeft):
            HStack(spacing: 10) {
                StarShape().fill(Palette.dawn).frame(width: 12, height: 12)
                Text(Copy.Season.preRamadan(daysLeft)).font(Typo.captionBold).foregroundStyle(Palette.ink)
                Text(Copy.Season.preRamadanBody).font(Typo.caption).foregroundStyle(Palette.ink2).lineLimit(1)
            }
        case .eid:
            Text("\(Copy.Season.eid(1)) · \(Copy.Season.eidBody)").font(Typo.captionBold).foregroundStyle(Palette.dawn)
        case .shawwal, .regular:
            EmptyView()
        }
    }
}

/// The signature card: today's wird inside the arch, under the current sky.
struct WirdHero: View {
    @Environment(AppModel.self) private var model
    var openReader: () -> Void

    var body: some View {
        let phase = SkyPhase.at(model.now, times: model.prayerTimes)
        let done = model.isWirdDone
        ZStack {
            SkyBackground(phase: phase)
            VStack(spacing: 0) {
                ZStack {
                    ArchProgress(progress: model.todayRecord.progress, done: done)
                        .frame(width: 200, height: 236)
                    VStack(spacing: 6) {
                        if done {
                            Image(systemName: "checkmark")
                                .font(.system(size: 26, weight: .semibold))
                                .foregroundStyle(Palette.onNight)
                            Text(Copy.Home.wirdDone).font(Typo.display(24)).foregroundStyle(Palette.onNight)
                            Text(Copy.Home.accepted).font(Typo.body).foregroundStyle(Palette.onNight.opacity(0.8))
                        } else {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(model.pagesReadToday.ar).font(Typo.display(66))
                                // RLM keeps the slash next to the first number in right-to-left order.
                                Text("\u{200F}/ \(model.targetToday.ar)").font(Typo.display(30)).opacity(0.65)
                            }
                            .foregroundStyle(Palette.onNight)
                            Text("\(Copy.Home.wirdLabel) · \(Copy.Home.pagesLeft(model.pagesLeftToday))")
                                .font(Typo.caption)
                                .foregroundStyle(Palette.onNight.opacity(0.85))
                        }
                    }
                    .padding(.top, 70)
                }
                .padding(.top, 24)

                Spacer(minLength: 16)

                Button(action: openReader) {
                    HStack(spacing: 8) {
                        Text(done ? Copy.Home.readMore : (model.pagesReadToday == 0 ? Copy.Home.startReading : Copy.Home.continueReading))
                        Text("· \(Copy.Reader.page(model.state.nextPage))")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Palette.night.opacity(0.55))
                    }
                }
                .buttonStyle(PrimaryButtonStyle(fill: Palette.onNight, text: Palette.night))
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
            if FeatureFlags.lock && model.settings.lockEnabled {
                VStack {
                    HStack {
                        Label(done ? Copy.Home.unlockedNote : Copy.Home.lockedNote, systemImage: done ? "lock.open" : "lock")
                            .font(Typo.small.weight(.semibold))
                            .foregroundStyle(Palette.onNight)
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(.white.opacity(0.14), in: Capsule())
                        Spacer()
                    }
                    Spacer()
                }
                .padding(16)
            }
        }
        .frame(height: 372)
        .clipShape(RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous))
        .accessibilityElement(children: .contain)
    }
}

/// «بعد كل صلاة»: the five prayers, each with the pages to read after it. Tap to log the prayer.
struct PrayerStrip: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let next = model.nextPrayer
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: model.settings.splitAfterPrayers ? "بعد كل صلاة" : Copy.Home.prayersTitle,
                          trailing: next.map { "\(Copy.Prayer.name($0.slot)) بعد \(ArabicDate.countdown(from: model.now, to: $0.time))" })
            HStack(spacing: 6) {
                ForEach(Array(PrayerSlot.obligatory.enumerated()), id: \.element) { i, slot in
                    PrayerCell(slot: slot,
                               time: model.prayerTimes?.time(slot)?.clock(model.timeZone).arabicDigits ?? "–",
                               pages: model.settings.splitAfterPrayers ? model.prayerSplit[i] : nil,
                               prayed: model.todayRecord.prayers.contains(slot),
                               isNext: next?.slot == slot && next.map { $0.time > model.now } == true)
                    .onTapGesture { model.togglePrayer(slot) }
                }
            }
            if model.season.isRamadan {
                HStack(spacing: 6) {
                    ForEach(PrayerSlot.ramadanExtras, id: \.self) { slot in
                        let prayed = model.todayRecord.prayers.contains(slot)
                        Button { model.togglePrayer(slot) } label: {
                            Label(Copy.Prayer.name(slot), systemImage: prayed ? "checkmark.circle.fill" : "circle")
                                .font(Typo.captionBold)
                                .foregroundStyle(prayed ? Palette.ink : Palette.ink2)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Palette.card, in: Capsule())
                                .overlay(Capsule().stroke(Palette.line))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: model.todayRecord.prayers)
    }
}

struct PrayerCell: View {
    let slot: PrayerSlot
    let time: String
    let pages: Int?
    let prayed: Bool
    let isNext: Bool

    var body: some View {
        VStack(spacing: 2) {
            Text(Copy.Prayer.name(slot)).font(.system(size: 13, weight: .semibold)).foregroundStyle(Palette.ink)
            Text(time).font(Typo.small).foregroundStyle(Palette.ink2)
            ZStack {
                Circle()
                    .fill(prayed ? Palette.ink : Color.clear)
                    .overlay(Circle().stroke(prayed ? Palette.ink : (isNext ? Palette.dawn : Palette.line), lineWidth: 1.5))
                if prayed {
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(Palette.paper)
                } else if let pages {
                    Text(pages.ar).font(Typo.display(17)).foregroundStyle(isNext ? Palette.dawn : Palette.ink2)
                }
            }
            .frame(width: 30, height: 30)
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(isNext ? Palette.dawn : Palette.line, lineWidth: isNext ? 1.5 : 1))
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Copy.Prayer.name(slot)) \(time)\(pages.map { "، \(Copy.Common.pages($0)) بعدها" } ?? "")")
        .accessibilityValue(prayed ? "صُلّيت" : "")
        .accessibilityAddTraits(.isButton)
    }
}

struct CircleSummaryCard: View {
    @Environment(AppModel.self) private var model
    var open: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: Copy.Circle.title, trailing: model.circles.primary?.name)
            Button(action: open) {
                if let circle = model.circles.primary {
                    HStack(spacing: 12) {
                        HStack(spacing: -9) {
                            ForEach(Array(circle.members.prefix(4).enumerated()), id: \.element.id) { i, m in
                                Avatar(name: m.name, colorIndex: i, ring: Palette.card)
                            }
                        }
                        VStack(alignment: .leading, spacing: 7) {
                            Text(Copy.Home.circleSummary(circle.doneTodayCount, circle.members.count))
                                .font(Typo.bodyBold).foregroundStyle(Palette.ink)
                            HStack(spacing: 2) {
                                ForEach(circle.khatmah) { slot in
                                    RoundedRectangle(cornerRadius: 2)
                                        .fill(slot.done ? Palette.sage : Palette.line)
                                        .frame(width: 5, height: 12)
                                }
                            }
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.left").font(.footnote.weight(.semibold)).foregroundStyle(Palette.ink3)
                    }
                    .card()
                } else {
                    HStack(spacing: 14) {
                        Image(systemName: "person.3.fill").font(.title3).foregroundStyle(Palette.dawn)
                            .frame(width: 44, height: 44).background(Palette.dawnSoft, in: Circle())
                        VStack(alignment: .leading, spacing: 3) {
                            Text(Copy.Home.circleEmpty).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                            Text(Copy.Home.circleEmptyBody).font(Typo.caption).foregroundStyle(Palette.ink2)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 0)
                    }
                    .card()
                }
            }
            .buttonStyle(.plain)
        }
    }
}
