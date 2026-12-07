import SwiftUI
import WirdCore

struct HomeView: View {
    @Environment(AppModel.self) private var model
    var openReader: () -> Void
    var openCircle: () -> Void
    var openSettings: () -> Void
    @State private var showLastTen = false
    @State private var showRecord = false

    @Environment(\.colorScheme) private var systemScheme

    var body: some View {
        let phase = model.skyPhase(system: systemScheme)
        NavigationStack {
            GeometryReader { geo in
                ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        // The painted door runs edge to edge behind the status bar and the date, in
                        // the light of the hour. The sky is left empty for the header; the ground melts
                        // into the page, and the reading panel stands on that threshold.
                        ZStack(alignment: .top) {
                            DoorScene(phase: phase, done: model.isWirdDone, progress: model.todayRecord.progress,
                                      pagesLeft: model.pagesLeftToday)
                                .frame(height: DoorScene.height(width: geo.size.width) + geo.safeAreaInsets.top)
                            header(phase)
                                .padding(.top, geo.safeAreaInsets.top + 4)
                                .padding(.horizontal, Metrics.gutter)
                        }
                        WirdPanel(openReader: openReader)
                            .padding(.horizontal, Metrics.gutter)
                            .padding(.top, -DoorScene.overlap)
                        VStack(alignment: .leading, spacing: 0) {
                            if model.season.isLastTenNights {
                                LastTenCard { showLastTen = true }.padding(.top, 26)
                            }
                            switch model.season {
                            case .eid, .shawwal: ShawwalCard().padding(.top, 26)
                            default: EmptyView()
                            }
                            PrayerStrip().padding(.top, 24).id("prayers")
                            CircleSummaryCard(open: openCircle).padding(.top, 30)
                        }
                        .padding(.horizontal, Metrics.gutter)
                        .padding(.bottom, 24)
                    }
                }
                .ignoresSafeArea(edges: .top)
                .scrollIndicators(.hidden)
                .onAppear {
                    // Screenshot route "home-prayers…": scrolled so the prayer row is in view.
                    if ScreenshotMode.screen?.hasPrefix("home-prayers") == true {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { proxy.scrollTo("prayers", anchor: .center) }
                    }
                }
                }
            }
            .background(phase.page.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showLastTen) { LastTenView().paperSheet(Palette.night) }
            .sheet(isPresented: $showRecord) { RecordView().presentationDetents([.large]).paperSheet() }
            .onAppear {
                if ScreenshotMode.screen == "lastten" { showLastTen = true }
                if ScreenshotMode.screen == "record" { showRecord = true }
            }
        }
        // After Maghrib (and at dawn) the whole Today screen turns to its night theme.
        .environment(\.colorScheme, phase.isDark ? .dark : .light)
        .animation(.easeInOut(duration: 1.2), value: phase)
    }

    private func header(_ phase: SkyPhase) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Image(systemName: phase.symbol).font(.system(size: 11, weight: .bold)).foregroundStyle(Palette.saffron)
                    Text(model.settings.displayName.isEmpty
                         ? ArabicDate.greeting(model.now, tz: model.timeZone)
                         : "\(ArabicDate.greeting(model.now, tz: model.timeZone))، \(model.settings.displayName)")
                        // Full ink at reduced strength: the soft grey vanished into the dawn pinks.
                        .font(Typo.captionBold).foregroundStyle(Palette.ink.opacity(phase.isDark ? 0.92 : 0.78))
                        .shadow(color: .black.opacity(phase.isDark ? 0.35 : 0), radius: 3, y: 1)
                }
                Text(ArabicDate.weekdayAndHijri(model.hijriToday, gregorian: model.now, tz: model.timeZone))
                    .font(Typo.display(24))
                    .foregroundStyle(Palette.ink)
            }
            Spacer()
            HStack(spacing: 8) {
                Button { showRecord = true } label: { StreakChip(days: model.streak) }
                    .buttonStyle(.plain)
                    .accessibilityHint(Copy.Record.title)
                RoundStepButton(symbol: "slider.horizontal.3", label: Copy.Settings.title, action: openSettings)
            }
            .padding(.top, 4)
        }
    }
}

/// Full-bleed painting of the Najdi wall and door in the light of the hour. The door stays closed
/// until today's reading is done; light gathers behind it as pages are read. At night the stars
/// twinkle and the lantern flickers. Tap the door: it tells you how many pages are left.
/// Stretches when the page is pulled down.
struct DoorScene: View {
    let phase: SkyPhase
    let done: Bool
    let progress: Double
    var pagesLeft: Int = 0
    @State private var knocks = 0
    @State private var bubble = false

    /// How far the reading panel stands on the scene's ground.
    static let overlap: CGFloat = 66
    /// Scene height below the status bar: the 2:3 painting minus some of its sky.
    static func height(width: CGFloat) -> CGFloat { width * 1.5 * 0.86 - 50 }

    var body: some View {
        GeometryReader { g in
            let pull = max(0, g.frame(in: .scrollView).minY)
            let size = CGSize(width: g.size.width, height: g.size.height + pull)
            let paint = PaintingGeometry(size: size)
            let door = paint.point(0.5, 0.62)
            let lantern = paint.point(0.898, 0.534)
            let doorTop = paint.point(0.36, 0.47), doorBottom = paint.point(0.64, 0.82)
            ZStack(alignment: .topLeading) {
                Image(phase.hero(open: done))
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.width, height: size.height, alignment: .bottom)
                    .clipped()
                    .id(phase.hero(open: done))
                    .transition(.opacity)
                if phase.hasStars {
                    StarField(dawn: phase == .dawn)
                        .frame(width: size.width, height: max(0, paint.point(0, 0.34).y))
                }
                if phase.lanternLit {
                    LanternGlow(radius: 64 * paint.scale)
                        .position(lantern)
                }
                if !done && progress > 0 {
                    // Warm light gathering behind the door as the pages are read.
                    RadialGradient(colors: [Color(hex: 0xFFD27A, alpha: 0.75 * progress), .clear],
                                   center: .center, startRadius: 4, endRadius: (40 + 110 * progress) * paint.scale)
                        .frame(width: 320 * paint.scale, height: 320 * paint.scale)
                        .position(door)
                        .blendMode(.screen)
                        .allowsHitTesting(false)
                }
                // The door answers a knock.
                Color.clear
                    .contentShape(Rectangle())
                    .frame(width: doorBottom.x - doorTop.x, height: doorBottom.y - doorTop.y)
                    .position(x: (doorTop.x + doorBottom.x) / 2, y: (doorTop.y + doorBottom.y) / 2)
                    .onTapGesture { knock() }
                    .accessibilityElement()
                    .accessibilityLabel(done ? Copy.Home.doorOpen : Copy.Home.doorKnock(pagesLeft))
                    .accessibilityAddTraits(.isButton)
                if bubble {
                    Text(done ? Copy.Home.doorOpen : Copy.Home.doorKnock(pagesLeft))
                        .font(Typo.captionBold)
                        .foregroundStyle(Palette.onAccent)
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(Capsule().fill(Color(hex: 0xFFFCF5)))
                        .overlay(Capsule().stroke(Color(hex: 0x141414), lineWidth: 2))
                        .background(Capsule().fill(Color(hex: 0x141414)).offset(y: 3))
                        .fixedSize()
                        .position(x: door.x, y: doorTop.y - 22)
                        .transition(.scale(scale: 0.6, anchor: .bottom).combined(with: .opacity))
                }
            }
            .frame(width: size.width, height: size.height)
            .modifier(Knock(trigger: knocks))
            .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.8),
                                         .init(color: .clear, location: 1)],
                                 startPoint: .top, endPoint: .bottom))
            .offset(y: -pull)
            .animation(.easeInOut(duration: 0.8), value: done)
            .animation(.easeInOut(duration: 1.2), value: phase)
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: knocks)
    }

    private func knock() {
        knocks += 1
        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { bubble = true }
        Task {
            try? await Task.sleep(for: .seconds(2.2))
            withAnimation(.easeOut(duration: 0.3)) { bubble = false }
        }
    }
}

/// A tiny double shake, like a knock on the door.
private struct Knock: ViewModifier {
    let trigger: Int
    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: CGFloat(0), trigger: trigger) { view, x in
            view.offset(x: x)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(3, duration: 0.05)
                CubicKeyframe(-3, duration: 0.08)
                CubicKeyframe(2, duration: 0.08)
                CubicKeyframe(0, duration: 0.1)
            }
        }
    }
}

/// Today's wird, standing on the threshold of the door: count, the page it ends on, progress and
/// the one button that matters.
struct WirdPanel: View {
    @Environment(AppModel.self) private var model
    var openReader: () -> Void

    var body: some View {
        let done = model.isWirdDone
        VStack(alignment: .leading, spacing: 12) {
            seasonLine
            HStack(alignment: .lastTextBaseline) {
                if done {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Copy.Home.wirdDone).font(Typo.display(26)).foregroundStyle(Palette.ink)
                        Text(Copy.Home.streak(model.streak)).font(Typo.caption).foregroundStyle(Palette.ink2)
                    }
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(model.pagesReadToday.ar).font(Typo.display(44)).foregroundStyle(Palette.ink)
                        Text(verbatim: "\u{200F}/ \(model.targetToday.ar)").font(Typo.display(22)).foregroundStyle(Palette.ink3)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        // With the lock on, the apps open with the door.
                        Text(Copy.Home.pagesLeft(model.pagesLeftToday)
                             + (FeatureFlags.lock && model.settings.lockEnabled ? Copy.Home.andAppsOpen : Copy.Home.andDoorOpens))
                            .font(Typo.captionBold).foregroundStyle(Palette.ink)
                        Text(Copy.Home.endsAt(min(Quran.pageCount, model.state.nextPage + model.pagesLeftToday - 1)))
                            .font(Typo.small).foregroundStyle(Palette.ink2)
                    }
                }
            }
            ChunkyProgress(value: model.todayRecord.progress)
            if !done, let catchUp = model.catchUp {
                CatchUpNote(info: catchUp)
            }
            Button(action: openReader) {
                HStack(spacing: 8) {
                    Text(done ? Copy.Home.readMore : (model.pagesReadToday == 0 ? Copy.Home.startReading : Copy.Home.continueReading))
                    Text(verbatim: "· \(Copy.Reader.page(model.state.nextPage))")
                        .font(Typo.ui(14, .medium))
                        .opacity(0.65)
                }
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(.top, 8)
        .sticker(padding: 16, radius: Metrics.heroRadius, lift: 4)
        .overlay(alignment: .topLeading) {
            TapeLabel(text: done ? Copy.Home.accepted : Copy.Home.wirdLabel, angle: -4)
                .padding(.leading, 18).offset(y: -11)
        }
    }

    @ViewBuilder private var seasonLine: some View {
        switch model.season {
        case let .ramadan(day, length, tonight):
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Spacer()
                    if model.season.isOddLastTenNight, let tonight {
                        Badge(text: "\(Copy.Season.night(tonight)) · \(Copy.Season.maybeQadr)", icon: "moon.stars.fill")
                    } else {
                        Text(model.season.isLastTenNights ? Copy.Season.lastTen : Copy.Season.ramadanLeft(length - day))
                            .font(Typo.smallBold).foregroundStyle(Palette.ink2)
                    }
                }
                BeadBar(total: length, filled: day - 1, current: day)
            }
        case let .preRamadan(daysLeft):
            HStack { Spacer(); Badge(text: Copy.Season.preRamadan(daysLeft), icon: "moon.stars.fill") }
        case .eid:
            HStack { Spacer(); Badge(text: "\(Copy.Season.eid(1)) · \(Copy.Season.eidBody)", fill: Palette.palmSoft, textColor: Palette.ink, icon: "sparkles") }
        case .shawwal, .regular:
            EmptyView()
        }
    }
}

/// Shown inside the wird panel when a khatmah has fallen behind: the new numbers, said kindly, and
/// one way to make it lighter. Never red, never a warning.
struct CatchUpNote: View {
    @Environment(AppModel.self) private var model
    let info: CatchUp

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Copy.Home.catchUpTitle(info.perDay, info.daysLeft))
                .font(Typo.captionBold).foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Text(Copy.Home.catchUpBody).font(Typo.caption).foregroundStyle(Palette.ink2)
                Spacer(minLength: 4)
                Button(Copy.Home.catchUpLighter(info.perDayIfExtended)) {
                    withAnimation(.spring(response: 0.4)) { model.moveFinishAWeekLater() }
                }
                .font(Typo.smallBold)
                .foregroundStyle(Palette.blue)
                .buttonStyle(.plain)
            }
        }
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
                                .overlay(Capsule().strokeBorder(prayed ? Palette.edge : Palette.ink3,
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
                // Same edge as every card and button in the app: a 2 pt ink outline on a hard ink
                // edge (StepButtonStyle). The prayer that's next also gets the saffron ring used for
                // "yours / now" elsewhere, ink-edged so it reads on every page colour.
                let tile = RoundedRectangle(cornerRadius: 16, style: .continuous)
                Image(Art.sky(slot.rawValue))
                    .resizable()
                    .scaledToFill()
                    .frame(width: 54, height: 54)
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
                                .overlay(Circle().stroke(Palette.edge, lineWidth: 2))
                                .offset(x: -7, y: -7)
                        } else if let pages, pages > 0 {
                            Text(pages.ar)
                                .font(Typo.display(12))
                                .foregroundStyle(Palette.edge)
                                .frame(width: 22, height: 22)
                                .background(Palette.saffron, in: Circle())
                                .overlay(Circle().stroke(Palette.edge, lineWidth: 2))
                                .offset(x: -7, y: -7)
                        }
                    }
            }
            .buttonStyle(StepButtonStyle())
            Text(Copy.Prayer.name(slot)).font(Typo.ui(12.5, .bold)).foregroundStyle(Palette.ink)
            Text(time).font(isNext ? Typo.smallBold : Typo.small).foregroundStyle(isNext ? Palette.ink : Palette.ink2)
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
            // No trailing count: the house art peeks over that corner, and the card's 30 slivers show it.
            SectionHeader(title: Copy.Circle.tab)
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
                    // The family house peeks over the card's top edge, its base hidden behind the card.
                    .background(alignment: .topTrailing) {
                        Image(Art.cutHouse).resizable().scaledToFit()
                            .frame(width: 92)
                            .padding(.trailing, 18)
                            .offset(y: -58)
                            .accessibilityHidden(true)
                    }
                } else {
                    HStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(Copy.Home.circleEmpty).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                            Text(Copy.Home.circleEmptyBody).font(Typo.caption).foregroundStyle(Palette.ink2)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 96)
                    }
                    .sticker(padding: 14)
                    // The family sits on the card's corner, spilling over its top edge.
                    .overlay(alignment: .bottomTrailing) {
                        Image(Art.cutFamily).resizable().scaledToFit()
                            .frame(width: 118)
                            .padding(.trailing, 6)
                            .padding(.bottom, 8)
                            .accessibilityHidden(true)
                    }
                }
            }
            .buttonStyle(.plain)
        }
    }
}
