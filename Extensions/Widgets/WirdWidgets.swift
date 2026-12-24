import SwiftUI
import WidgetKit
import WirdCore

/// The Home and Lock Screen widgets: today's reading, and the day's prayers. The app leaves a
/// snapshot in the App Group (AppModel.syncWidgets) and WidgetTimeline works out the next thirty
/// hours from it, so they turn with each prayer and start each new reading day on their own.
@main
struct WirdWidgets: WidgetBundle {
    var body: some Widget {
        WirdWidget()
        PrayersWidget()
    }
}

struct WirdEntry: TimelineEntry {
    /// nil until the app has been opened once.
    let moment: WidgetMoment?
    let hijri: String
    let city: String
    var date: Date { moment?.date ?? .now }
}

struct WirdProvider: TimelineProvider {
    private var snapshot: WidgetSnapshot? { WidgetSnapshot.load(from: UserDefaults(suiteName: SharedProgress.groupID)) }

    func placeholder(in context: Context) -> WirdEntry { entry(.sample, at: .now) }

    func getSnapshot(in context: Context, completion: @escaping (WirdEntry) -> Void) {
        // The gallery shows believable reading before there is any of your own.
        completion(entry(snapshot ?? (context.isPreview ? .sample : nil), at: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WirdEntry>) -> Void) {
        guard let snapshot else {
            // The app reloads the widgets itself once it has something to show, but this is also what a phone just
            // restarted answers until it is first unlocked. The app then has nothing new to say, so it reloads
            // nothing, and «يلزم فتح التطبيق أولًا» stood there until the next page was read. Ask again in an hour.
            return completion(Timeline(entries: [entry(nil, at: .now)], policy: .after(.now.addingTimeInterval(3600))))
        }
        let moments = WidgetTimeline.moments(snapshot, from: .now)
        completion(Timeline(entries: moments.map { WirdEntry(moment: $0, hijri: snapshot.dateLine(at: $0.date), city: snapshot.location.cityName ?? "") }, policy: .atEnd))
    }

    private func entry(_ snapshot: WidgetSnapshot?, at date: Date) -> WirdEntry {
        WirdEntry(moment: snapshot.map { WidgetTimeline.moment($0, at: date) }, hijri: snapshot?.dateLine(at: date) ?? "",
                  city: snapshot?.location.cityName ?? "")
    }
}

struct WirdWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "wird", provider: WirdProvider()) { WirdWidgetEntry(entry: $0) }
            .configurationDisplayName(Copy.Widget.wirdName)
            .description(Copy.Widget.wirdDescription)
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
            .contentMarginsDisabled()
    }
}

struct PrayersWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "prayers", provider: WirdProvider()) { PrayersWidgetEntry(entry: $0) }
            .configurationDisplayName(Copy.Widget.prayersName)
            .description(Copy.Widget.prayersDescription)
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
            .contentMarginsDisabled()
    }
}

private struct WirdWidgetEntry: View {
    let entry: WirdEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.showsWidgetContainerBackground) private var picture

    var body: some View {
        // On every size: the Lock Screen's had no link, and a tap opened whichever tab was left open.
        content.widgetURL(URL(string: "khatmatalbait://read"))
    }

    @ViewBuilder private var content: some View {
        if let moment = entry.moment {
            switch family {
            case .accessoryCircular:
                Gauge(value: moment.hasReading ? moment.progress : 0) {
                    Image(systemName: "book.closed.fill")
                } currentValueLabel: {
                    if moment.isDone { Image(systemName: "checkmark") } else if moment.hasReading { Text(moment.pagesLeft.ar) }
                    else { Image(systemName: "book.closed.fill") }
                }
                .gaugeStyle(.accessoryCircular)
                .accessibilityLabel(words(moment))
                .containerBackground(for: .widget) { AccessoryWidgetBackground() }
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 3) {
                    Label(Copy.Home.wirdLabel, systemImage: "book.closed.fill").font(.headline).widgetAccentable()
                    Text(words(moment)).font(.body)
                    if moment.hasReading { ProgressView(value: moment.progress).progressViewStyle(.linear) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .arabic()
                .containerBackground(for: .widget) { Color.clear }
            case .accessoryInline:
                Label(words(moment), systemImage: "book.closed.fill")
                    .containerBackground(for: .widget) { Color.clear }
            case .systemMedium:
                WirdMediumFace(moment: moment, bare: !picture)
                    .modifier(PageFace(moment: moment))
            default:
                WirdSmallFace(moment: moment, bare: !picture)
                    .arabic(picture ? moment.scheme : nil)
                    .containerBackground(for: .widget) {
                        GeometryReader { g in HousePicture(moment: moment, side: max(g.size.width, g.size.height)) }
                    }
            }
        } else {
            EmptyFace()
        }
    }

    private func words(_ m: WidgetMoment) -> String {
        if m.isDone { return Copy.Home.wirdDone }
        guard m.hasReading else { return m.paused ? Copy.Widget.rest : Copy.Widget.nothing }
        return Copy.Home.pagesLeft(m.pagesLeft)
    }
}

private struct PrayersWidgetEntry: View {
    let entry: WirdEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.showsWidgetContainerBackground) private var picture

    var body: some View { content.widgetURL(URL(string: "khatmatalbait://today")) }

    @ViewBuilder private var content: some View {
        if let moment = entry.moment {
            switch family {
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 2) {
                    Text(Copy.Widget.nextPrayer).font(.headline).widgetAccentable()
                    Text(line(moment)).font(.title3.weight(.semibold))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .arabic()
                .containerBackground(for: .widget) { Color.clear }
            case .accessoryInline:
                Text(line(moment)).containerBackground(for: .widget) { Color.clear }
            case .systemMedium:
                PrayersMediumFace(moment: moment, date: entry.hijri, city: entry.city, bare: !picture)
                    .modifier(PageFace(moment: moment))
            default:
                PrayerSmallFace(moment: moment, bare: !picture)
                    .arabic(picture ? moment.scheme : nil)
                    .containerBackground(for: .widget) {
                        GeometryReader { g in HousePicture(moment: moment, side: max(g.size.width, g.size.height)) }
                    }
            }
        } else {
            EmptyFace()
        }
    }

    private func line(_ m: WidgetMoment) -> String {
        m.next.map { "\(Copy.Prayer.name($0.slot)) \($0.time.clock(m.timeZone).arabicDigits)" } ?? Copy.Widget.empty
    }
}

/// The medium widgets stand on the app's plain page, night ink after Maghrib.
private struct PageFace: ViewModifier {
    let moment: WidgetMoment
    @Environment(\.showsWidgetContainerBackground) private var picture

    func body(content: Content) -> some View {
        content
            .arabic(picture ? moment.scheme : nil)
            .containerBackground(for: .widget) {
                moment.scheme == .dark ? Palette.plainCardNight : Color(hex: 0xFFFCF5)
            }
    }
}

/// Before the app is first opened.
private struct EmptyFace: View {
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if family == .accessoryCircular {
                Image(systemName: "book.closed.fill")
            } else {
                Text(Copy.Widget.empty).font(Typo.ui(14, .bold)).multilineTextAlignment(.center).padding(12)
            }
        }
        .arabic()
        .containerBackground(for: .widget) { Color(light: 0xFFFCF5, dark: 0x1E1B1A) }
    }
}

private extension View {
    /// Arabic and right to left whatever the phone's language, as in the app. `scheme` only where the widget
    /// stands on its own picture or page: StandBy takes that away and leaves black, where the day's dark ink
    /// couldn't be read, so there the ink is iOS's to choose.
    func arabic(_ scheme: ColorScheme? = nil) -> some View {
        environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "ar"))
            .modifier(OptionalScheme(scheme: scheme))
    }
}

private struct OptionalScheme: ViewModifier {
    let scheme: ColorScheme?
    func body(content: Content) -> some View {
        if let scheme { content.environment(\.colorScheme, scheme) } else { content }
    }
}
