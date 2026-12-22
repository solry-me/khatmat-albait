import SwiftUI
import WirdCore

/// «أدوات الشاشة»: the widgets as they'd look now, with your own reading and prayers, and how to
/// put one on the Home or Lock Screen (iOS lets no app add one itself).
struct WidgetsSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let snapshot = model.widgetSnapshot
        let moment = WidgetTimeline.moment(snapshot, at: model.now)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ScreenHeader(title: Copy.Widget.title, subtitle: Copy.Widget.hint)
                    .padding(.top, 22)
                VStack(spacing: 14) {
                    HStack(spacing: 14) {
                        square(WirdSmallFace(moment: moment), moment)
                        square(PrayerSmallFace(moment: moment), moment)
                    }
                    wide(WirdMediumFace(moment: moment), moment)
                    wide(PrayersMediumFace(moment: moment, date: snapshot.dateLine(at: model.now), city: snapshot.location.cityName ?? ""), moment)
                }
                // A widget's text doesn't grow with these pages: its frame is fixed, as on the
                // Home Screen, and the words under it say how to add one at any size.
                .dynamicTypeSize(...DynamicTypeSize.large)
                steps(Copy.Widget.homeTitle, Copy.Widget.homeSteps)
                steps(Copy.Widget.lockTitle, Copy.Widget.lockSteps)
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .plainPage()
        .environment(\.layoutDirection, .rightToLeft)
    }

    private func square<Face: View>(_ face: Face, _ moment: WidgetMoment) -> some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                GeometryReader { g in
                    ZStack {
                        HousePicture(moment: moment, side: g.size.width)
                        face
                    }
                }
            }
            .modifier(WidgetFrame(moment: moment))
    }

    private func wide<Face: View>(_ face: Face, _ moment: WidgetMoment) -> some View {
        Color.clear
            .aspectRatio(364 / 170, contentMode: .fit)
            .overlay { face }
            .background(moment.scheme == .dark ? Palette.plainCardNight : Color(hex: 0xFFFCF5))
            .modifier(WidgetFrame(moment: moment))
    }

    private func steps(_ title: String, _ lines: [String]) -> some View {
        GroupCard(title: title) {
            ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                if i > 0 { DashedDivider() }
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text((i + 1).ar).font(Typo.display(17)).foregroundStyle(Palette.tabTint)
                    Text(line).font(Typo.body).foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 10)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// The Home Screen's rounded widget, in the light its painting has.
private struct WidgetFrame: ViewModifier {
    let moment: WidgetMoment

    func body(content: Content) -> some View {
        content
            .environment(\.colorScheme, moment.scheme)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: .black.opacity(0.14), radius: 8, y: 3)
    }
}
