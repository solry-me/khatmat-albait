import SwiftUI
import WirdCore

// The widgets' faces. They live apart from the extension so the app can show them too (Settings'
// «أدوات الشاشة» sheet and the CI screenshots draw these same views). Nothing here is a control:
// a tap on a widget opens the app.

private extension View {
    /// A widget's frame never grows, so its words grow with iOS's text size only as far as they still fit.
    func widgetText() -> some View { dynamicTypeSize(...DynamicTypeSize.xxLarge) }
}

/// Today's reading at the hour's own house, small: the pages left in its sky, a window lit for each third read at
/// night, and the door open once it's done, as on Home.
struct WirdSmallFace: View {
    let moment: WidgetMoment
    /// A tinted or clear Home Screen takes the picture away: a bar stands in for the windows.
    var bare = false

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            WirdWords(moment: moment, size: 25)
                .shadow(color: bare ? .clear : (moment.sky.dominant.isDark ? Color.black : Color.white).opacity(0.35), radius: 5)
            Spacer(minLength: 0)
            if bare && moment.hasReading { WidgetBar(moment: moment) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(16)
        .widgetText()
    }
}

/// The same reading beside its house, with the place it carries on from.
struct WirdMediumFace: View {
    let moment: WidgetMoment
    var bare = false

    var body: some View {
        GeometryReader { g in
            HStack(spacing: 0) {
                // The largest number the widget is tall enough for. At 32 the column is 153 points, and the smallest
                // iPhone's widget 148: its last line was cut, and with larger text it was on every iPhone.
                ViewThatFits(in: .vertical) {
                    column(32)
                    column(26)
                    column(20)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !bare {
                    HousePicture(moment: moment, side: g.size.height)
                }
            }
        }
        .widgetText()
    }

    private func column(_ size: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            WirdWords(moment: moment, size: size)
            Spacer(minLength: 8)
            if moment.hasReading {
                WidgetBar(moment: moment)
                Text(moment.isDone ? Copy.Home.pagesToday(moment.pagesRead) : Copy.Home.continueFrom(moment.place))
                    .font(Typo.ui(12, .medium)).foregroundStyle(Palette.ink2)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .padding(.top, 8)
            }
        }
        .padding(18)
    }
}

/// The five prayers in their skies with today's times, under the date: the day card's row.
struct PrayersMediumFace: View {
    let moment: WidgetMoment
    let date: String
    let city: String
    var bare = false
    /// iOS's Differentiate Without Colour: a check by the name of a prayer that is ticked, as on Home.
    @Environment(\.accessibilityDifferentiateWithoutColor) private var withoutColour

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(date).font(Typo.display(17)).foregroundStyle(Palette.ink)
                Spacer(minLength: 8)
                // Whose times these are; the next prayer is already in the row below.
                Text(city).font(Typo.ui(13, .medium)).foregroundStyle(Palette.ink2)
            }
            .lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 6)
            HStack(alignment: .top, spacing: 0) {
                ForEach(moment.prayers, id: \.slot) { prayer in
                    let prayed = moment.prayed.contains(prayer.slot)
                    let now = moment.current == prayer.slot
                    VStack(spacing: 3) {
                        if bare {
                            Image(systemName: prayed ? "checkmark" : "circle.dotted")
                                .font(.system(size: 15, weight: .bold)).frame(maxHeight: 28)
                        } else {
                            // Lit once prayed, as on Home.
                            // As tall as the words leave it, up to 46: on the smallest iPhone, and on any with
                            // larger text, the date and the times were cut instead.
                            GeometryReader { g in
                                let side = min(46, g.size.width, g.size.height)
                                PrayerSky(slot: prayer.slot, side: side)
                                    .clipShape(RoundedRectangle(cornerRadius: side * 0.3, style: .continuous))
                                    .saturation(prayed ? 1 : (now ? 0.6 : 0.25))
                                    .opacity(prayed ? 1 : (now ? 0.85 : 0.5))
                                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                            }
                            .frame(minHeight: 20, maxHeight: 46)
                            .padding(.bottom, 2)
                        }
                        HStack(spacing: 2) {
                            if prayed && withoutColour && !bare {
                                Image(systemName: "checkmark").font(.system(size: 9, weight: .heavy)).foregroundStyle(Palette.palmDeep)
                            }
                            Text(Copy.Prayer.name(prayer.slot))
                                .font(Typo.ui(12, now ? .bold : .medium)).foregroundStyle(now ? Palette.ink : Palette.ink2)
                        }
                        Text(prayer.time.clock(moment.timeZone).arabicDigits)
                            .font(Typo.ui(12, .bold)).foregroundStyle(now ? Palette.ink : Palette.ink2)
                    }
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Copy.Home.prayerStep(Copy.Prayer.name(prayer.slot),
                                                            time: prayer.time.clock(moment.timeZone).arabicDigits, pages: 0))
                    .accessibilityValue(prayed ? Copy.Home.prayed : (now ? Copy.Home.prayerNow : ""))
                }
            }
            // Before the space over it, which would take half of what is left.
            .layoutPriority(1)
        }
        .padding(16)
        .widgetText()
    }
}

/// The next prayer in the hour's own sky, small.
struct PrayerSmallFace: View {
    let moment: WidgetMoment
    var bare = false

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            if let next = moment.next {
                Text(Copy.Widget.nextPrayer).font(Typo.ui(12, .bold)).opacity(0.85)
                Text(verbatim: "\(Copy.Prayer.name(next.slot)) \(next.time.clock(moment.timeZone).arabicDigits)")
                    .font(Typo.display(23)).lineLimit(1).minimumScaleFactor(0.6)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Palette.ink)
        .shadow(color: bare ? .clear : (moment.sky.dominant.isDark ? Color.black : Color.white).opacity(0.35), radius: 5)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(16)
        .widgetText()
        .accessibilityElement(children: .combine)
    }
}

/// The reading in words: what's left, or that it's done, or that nothing is due.
private struct WirdWords: View {
    let moment: WidgetMoment
    let size: CGFloat

    var body: some View {
        // The same two lines whatever the day: where iOS moves from one hour's widget to the next, their words change
        // at once (`WirdWidgets`), and nothing fades through anything.
        let due = moment.isDone || moment.hasReading
        VStack(alignment: .leading, spacing: 1) {
            Text(!moment.isDone && moment.hasReading ? Copy.Widget.left : Copy.Home.wirdLabel)
                .font(Typo.ui(12, .bold)).opacity(0.85)
            Text(moment.isDone ? Copy.Widget.done : moment.hasReading ? Copy.Common.pages(moment.pagesLeft)
                 : moment.paused ? Copy.Widget.rest : Copy.Widget.nothing)
                .font(Typo.display(due ? size : size * 0.8))
        }
        .foregroundStyle(Palette.ink)
        .lineLimit(1).minimumScaleFactor(0.6)
        .accessibilityElement(children: .combine)
    }
}

/// The day's reading as the app's bar: amber while it goes on, palm once done.
private struct WidgetBar: View {
    let moment: WidgetMoment

    var body: some View {
        ReadingProgressBar(fraction: moment.progress, fill: moment.isDone ? Palette.palmDeep : Palette.amber, height: 9)
            .accessibilityHidden(true)
    }
}

/// Home's house at this hour, square: its windows lit with the reading, its door open once done. No
/// sun: the words sit in that sky.
struct HousePicture: View {
    let moment: WidgetMoment
    let side: CGFloat

    var body: some View {
        var sky = moment.sky
        sky.sun = nil
        return SkyPainting(moment: sky, size: CGSize(width: side, height: side), doorOpen: moment.isDone,
                           lights: moment.litWindows, fixed: true)
    }
}

extension WidgetMoment {
    /// A widget turns to the night theme with its painting, as Home does.
    var scheme: ColorScheme { sky.dominant.isDark ? .dark : .light }
}
