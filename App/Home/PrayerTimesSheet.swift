import SwiftUI
import WirdCore

/// «مواقيت اليوم»: the five prayers and the sunrise with their times, from the day card's header.
/// Home itself only counts down to the next one.
struct PrayerTimesSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let times = model.prayerDayTimes
        let next = model.nextPrayer
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ScreenHeader(title: Copy.Prayer.timesTitle, subtitle: place)
                    .padding(.top, 26)
                GroupCard {
                    ForEach(Array(PrayerSlot.obligatory.enumerated()), id: \.element) { i, slot in
                        if i > 0 { DashedDivider() }
                        row(name: Copy.Prayer.name(slot), time: times?.time(slot),
                            // Tomorrow's Fajr is next once Isha is in: today's row isn't it.
                            next: next?.slot == slot && next?.time == times?.time(slot)) {
                            PrayerSky(slot: slot, side: 38).glassRim(radius: 11)
                        }
                        if slot == .fajr {
                            DashedDivider()
                            // When Fajr's time ends. Not a prayer, so no picture and quieter words.
                            row(name: Copy.Prayer.sunrise, time: times?.sunrise, quiet: true) {
                                Image(systemName: "sunrise").font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(Palette.ink2)
                                    .frame(width: 38, height: 38)
                                    .accessibilityHidden(true)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .environment(\.layoutDirection, .rightToLeft)
    }

    /// The city and how the times are worked out: «الرياض، أم القرى».
    private var place: String {
        [model.settings.effectiveLocation.cityName, Copy.Prayer.method(model.settings.effectiveMethod)]
            .compactMap { $0 }.joined(separator: "، ")
    }

    private func row<Icon: View>(name: String, time: Date?, next: Bool = false, quiet: Bool = false,
                                 @ViewBuilder icon: @escaping () -> Icon) -> some View {
        ListRow(title: name, subtitle: next ? Copy.Prayer.next : nil, titleColor: quiet ? Palette.ink2 : Palette.ink, icon: icon) {
            Text(time?.clock(model.timeZone).arabicDigits ?? "–")
                .font(quiet ? Typo.ui(16, .medium) : Typo.display(19))
                .foregroundStyle(quiet ? Palette.ink2 : Palette.ink)
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}
