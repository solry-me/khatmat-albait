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
                    seasonStrip.padding(.top, 12)
                    WirdHero(openReader: openReader).padding(.top, 14)
                    if model.season.isLastTenNights {
                        LastTenCard { showLastTen = true }.padding(.top, 16)
                    }
                    switch model.season {
                    case .eid, .shawwal: ShawwalCard().padding(.top, 16)
                    default: EmptyView()
                    }
                    PrayerStrip().padding(.top, 22)
                    CircleSummaryCard(open: openCircle).padding(.top, 22)
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.bottom, 96)
            }
            .background(Palette.paper.ignoresSafeArea())
            .scrollIndicators(.hidden)
            .sheet(isPresented: $showLastTen) { LastTenView() }
            .onAppear { if ScreenshotMode.screen == "lastten" { showLastTen = true } }
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 1) {
                Text(model.settings.displayName.isEmpty
                     ? ArabicDate.greeting(model.now, tz: model.timeZone)
                     : "\(ArabicDate.greeting(model.now, tz: model.timeZone))، \(model.settings.displayName)")
                    .font(Typo.caption).foregroundStyle(Palette.ink2)
                Text(ArabicDate.weekdayAndHijri(model.hijriToday, gregorian: model.now, tz: model.timeZone))
                    .font(Typo.display(23))
                    .foregroundStyle(Palette.ink)
            }
            Spacer()
            StreakChip(days: model.streak)
        }
        .padding(.top, 6)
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
                        Badge(text: "\(Copy.Season.night(tonight)) · \(Copy.Season.maybeQadr)", icon: "moon.stars.fill")
                    }
                }
                BeadBar(total: length, filled: day - 1, current: day)
            }
        case let .preRamadan(daysLeft):
            HStack(spacing: 10) {
                Badge(text: Copy.Season.preRamadan(daysLeft), icon: "moon.stars.fill")
                Text(Copy.Season.preRamadanBody).font(Typo.caption).foregroundStyle(Palette.ink2).lineLimit(1)
            }
        case .eid:
            Badge(text: "\(Copy.Season.eid(1)) · \(Copy.Season.eidBody)", fill: Palette.palmSoft, icon: "sparkles")
        case .shawwal, .regular:
            EmptyView()
        }
    }
}

/// The signature card: a painted Najdi door. Light leaks through as pages are read; when the
/// wird is done the door is open.
struct WirdHero: View {
    @Environment(AppModel.self) private var model
    var openReader: () -> Void

    var body: some View {
        let done = model.isWirdDone
        let progress = model.todayRecord.progress
        VStack(spacing: 0) {
            ZStack(alignment: .topLeading) {
                ZStack {
                    Image(done ? Art.doorOpen : Art.doorClosed)
                        .resizable()
                        .scaledToFill()
                        .frame(height: 236, alignment: .bottom)
                        .frame(maxWidth: .infinity)
                        .clipped()
                        .transition(.opacity)
                        .id(done)
                    if !done && progress > 0 {
                        // Warm light gathering behind the door as the wird fills up.
                        RadialGradient(colors: [Color(hex: 0xFFD27A, alpha: 0.75 * progress), .clear],
                                       center: UnitPoint(x: 0.5, y: 0.78), startRadius: 4, endRadius: 40 + 120 * progress)
                            .blendMode(.screen)
                            .allowsHitTesting(false)
                    }
                }
                .frame(height: 236)
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: Metrics.heroRadius - 2, topTrailingRadius: Metrics.heroRadius - 2, style: .continuous))

                TapeLabel(text: done ? Copy.Home.accepted : Copy.Home.wirdLabel, angle: 4)
                    .padding(.top, 14).padding(.leading, 14)
                if FeatureFlags.lock && model.settings.lockEnabled {
                    HStack { Spacer()
                        Badge(text: done ? Copy.Home.unlockedNote : Copy.Home.lockedNote,
                              fill: done ? Palette.palmSoft : Palette.redSoft, icon: done ? "lock.open.fill" : "lock.fill")
                    }
                    .padding(14)
                }
            }
            .animation(.easeInOut(duration: 0.8), value: done)

            Rectangle().fill(Palette.edge.opacity(0.85)).frame(height: 1.5)

            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .lastTextBaseline) {
                    if done {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(Copy.Home.wirdDone).font(Typo.display(26)).foregroundStyle(Palette.ink)
                            Text(Copy.Home.streak(model.streak)).font(Typo.caption).foregroundStyle(Palette.ink2)
                        }
                    } else {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(model.pagesReadToday.ar).font(Typo.display(44)).foregroundStyle(Palette.ink)
                            Text("\u{200F}/ \(model.targetToday.ar)").font(Typo.display(22)).foregroundStyle(Palette.ink3)
                        }
                        Spacer()
                        Text(Copy.Home.pagesLeft(model.pagesLeftToday) + " ويُفتح الباب")
                            .font(Typo.captionBold).foregroundStyle(Palette.ink2)
                    }
                }
                ChunkyProgress(value: progress)
                Button(action: openReader) {
                    HStack(spacing: 8) {
                        Text(done ? Copy.Home.readMore : (model.pagesReadToday == 0 ? Copy.Home.startReading : Copy.Home.continueReading))
                        Text("· \(Copy.Reader.page(model.state.nextPage))")
                            .font(Typo.ui(14, .medium))
                            .opacity(0.65)
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
            }
            .padding(16)
        }
        .background(RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous).fill(Palette.card))
        .clipShape(RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous).stroke(Palette.edge.opacity(0.85), lineWidth: 1.5))
        .background(RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous).fill(Palette.edge.opacity(0.85)).offset(y: 4))
        .padding(.bottom, 4)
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
            .overlay(Capsule().stroke(Palette.edge.opacity(0.85), lineWidth: 1.5))
        }
        .frame(height: 14)
        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: value)
        .accessibilityElement()
        .accessibilityLabel(Copy.Home.wirdLabel)
        .accessibilityValue("\(Int(value * 100))٪")
    }
}

/// «بعد كل صلاة»: five raised sky tiles joined by a dashed path. Each shows the pages to read
/// after that prayer; tapping logs the prayer.
struct PrayerStrip: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let next = model.nextPrayer
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: model.settings.splitAfterPrayers ? "بعد كل صلاة" : Copy.Home.prayersTitle,
                          trailing: next.map { "\(Copy.Prayer.name($0.slot)) بعد \(ArabicDate.countdown(from: model.now, to: $0.time))" })
            ZStack(alignment: .top) {
                Line()
                    .stroke(Palette.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                    .frame(height: 1)
                    .padding(.horizontal, 30)
                    .padding(.top, 28)
                HStack(spacing: 0) {
                    ForEach(Array(PrayerSlot.obligatory.enumerated()), id: \.element) { i, slot in
                        PrayerStep(slot: slot,
                                   time: model.prayerTimes?.time(slot)?.clock(model.timeZone).arabicDigits ?? "–",
                                   pages: model.settings.splitAfterPrayers ? model.prayerSplit[i] : nil,
                                   prayed: model.todayRecord.prayers.contains(slot),
                                   isNext: next?.slot == slot && next.map { $0.time > model.now } == true) {
                            model.togglePrayer(slot)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            if model.season.isRamadan {
                HStack(spacing: 8) {
                    ForEach(PrayerSlot.ramadanExtras, id: \.self) { slot in
                        let prayed = model.todayRecord.prayers.contains(slot)
                        Button { model.togglePrayer(slot) } label: {
                            Label(Copy.Prayer.name(slot), systemImage: prayed ? "checkmark.circle.fill" : "circle.dashed")
                                .font(Typo.captionBold)
                                .foregroundStyle(prayed ? Palette.edge : Palette.ink2)
                                .frame(maxWidth: .infinity).frame(height: 40)
                                .background(prayed ? Palette.palmSoft : Palette.card, in: Capsule())
                                .overlay(Capsule().strokeBorder(prayed ? Palette.edge.opacity(0.85) : Palette.ink3,
                                                                style: StrokeStyle(lineWidth: 1.5, dash: prayed ? [] : [5, 4])))
                        }
                        .buttonStyle(.plain)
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
    let pages: Int?
    let prayed: Bool
    let isNext: Bool
    let action: () -> Void

    var body: some View {
        VStack(spacing: 5) {
            Button(action: action) {
                Image(Art.sky(slot.rawValue))
                    .resizable()
                    .scaledToFill()
                    .frame(width: 54, height: 54)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(isNext ? Palette.saffron : Palette.edge.opacity(0.85), lineWidth: isNext ? 3 : 1.5))
                    .saturation(prayed ? 1 : 0.9)
                    .overlay(alignment: .topLeading) {
                        if prayed {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .heavy))
                                .foregroundStyle(.white)
                                .frame(width: 22, height: 22)
                                .background(Palette.palm, in: Circle())
                                .overlay(Circle().stroke(Palette.edge, lineWidth: 1.2))
                                .offset(x: -7, y: -7)
                        } else if let pages, pages > 0 {
                            Text(pages.ar)
                                .font(Typo.display(12))
                                .foregroundStyle(Palette.edge)
                                .frame(width: 22, height: 22)
                                .background(Palette.saffron, in: Circle())
                                .overlay(Circle().stroke(Palette.edge, lineWidth: 1.2))
                                .offset(x: -7, y: -7)
                        }
                    }
            }
            .buttonStyle(StepButtonStyle())
            Text(Copy.Prayer.name(slot)).font(Typo.ui(12.5, .bold)).foregroundStyle(Palette.ink)
            Text(time).font(Typo.small).foregroundStyle(isNext ? Palette.red : Palette.ink2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Copy.Prayer.name(slot)) \(time)\(pages.map { "، \(Copy.Common.pages($0)) بعدها" } ?? "")")
        .accessibilityValue(prayed ? "صُلّيت" : "")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { action() }
    }
}

struct CircleSummaryCard: View {
    @Environment(AppModel.self) private var model
    var open: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: Copy.Circle.title, trailing: model.circles.primary.map { Copy.Circle.juzDone($0.juzDoneCount) })
            Button(action: open) {
                if let circle = model.circles.primary {
                    HStack(spacing: 12) {
                        HStack(spacing: -12) {
                            ForEach(Array(circle.members.prefix(3).enumerated()), id: \.element.id) { i, m in
                                Avatar(name: m.name, colorIndex: i, kind: m.avatar.flatMap(AvatarKind.init(rawValue:)), size: 34)
                            }
                        }
                        .fixedSize()
                        VStack(alignment: .leading, spacing: 6) {
                            Text(circle.name).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                            Text(Copy.Home.circleSummary(circle.doneTodayCount, circle.members.count))
                                .font(Typo.caption).foregroundStyle(Palette.ink2)
                            // Flexible: 30 slivers share whatever width is left.
                            HStack(spacing: 1.5) {
                                ForEach(circle.khatmah) { slot in
                                    RoundedRectangle(cornerRadius: 1.5)
                                        .fill(slot.done ? Palette.saffron : Palette.line)
                                        .frame(maxWidth: 6, minHeight: 10, maxHeight: 10)
                                }
                            }
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.left").font(.footnote.weight(.bold)).foregroundStyle(Palette.ink3)
                    }
                    .sticker(padding: 14)
                } else {
                    HStack(spacing: 14) {
                        Image(Art.family).resizable().scaledToFill()
                            .frame(width: 64, height: 64)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(Copy.Home.circleEmpty).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                            Text(Copy.Home.circleEmptyBody).font(Typo.caption).foregroundStyle(Palette.ink2)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 0)
                    }
                    .dashed(padding: 12)
                }
            }
            .buttonStyle(.plain)
        }
    }
}
