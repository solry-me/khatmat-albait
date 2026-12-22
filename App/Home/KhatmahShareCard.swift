import SwiftUI
import WirdCore

/// A finished khatmah as a picture to send (WhatsApp, a status): the house at the hour it was
/// finished, its door open and every vent lit, the words in its sky and the app's name on its
/// ground. No numbers and no invitation: it is someone's khatmah, not an advert.
struct KhatmahShareCard: View {
    let title: String
    let line: String
    let date: String
    let moment: SkyMoment

    static let size = CGSize(width: 380, height: 475)       // 4:5

    @MainActor static func render(title: String, line: String, date: String, moment: SkyMoment) -> Image? {
        let card = KhatmahShareCard(title: title, line: line, date: date, moment: moment)
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "ar"))
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        return renderer.uiImage.map { Image(uiImage: $0) }
    }

    var body: some View {
        let dark = moment.dominant.isDark
        // No sun or moon: the words stand in that sky.
        let sky: SkyMoment = { var m = moment; m.sun = nil; m.moon = 0; return m }()
        ZStack {
            SkyPainting(moment: sky, size: Self.size, doorOpen: true, lights: 5, fixed: true)
            VStack(spacing: 0) {
                Text(title).font(Typo.display(38))
                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.6)
                Text(line).font(Typo.display(19, bold: false)).padding(.top, 2)
                    .multilineTextAlignment(.center)
                Text(date).font(Typo.ui(15, .medium)).opacity(0.85).padding(.top, 10)
                Spacer(minLength: 0)
                // On the sand, which stays light until Isha whatever the sky does.
                Text(Copy.appName).font(Typo.display(18))
                    .environment(\.colorScheme, moment.dominant == .isha ? .dark : .light)
            }
            .foregroundStyle(Palette.ink)
            .shadow(color: (dark ? Color.black : Color.white).opacity(0.25), radius: 8)
            .padding(.top, 40).padding(.bottom, 14).padding(.horizontal, 28)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .environment(\.colorScheme, dark ? .dark : .light)
        .dynamicTypeSize(.large)        // a picture's own type, whatever the phone's
    }
}

/// «مشاركة الختمة»: the picture is drawn once, off the main path, and the button waits for it.
struct KhatmahShareButton: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var systemScheme
    let title: String
    let line: String
    /// «مشاركة» alone, beside words that already say what was finished.
    var short = false
    @State private var card: Image?

    private var label: some View {
        Label(short ? Copy.Circle.share : Copy.Circle.shareKhatmah, systemImage: "square.and.arrow.up")
    }

    var body: some View {
        Group {
            if let card {
                ShareLink(item: card, preview: SharePreview(title, image: card)) {
                    label
                }
                .accessibilityLabel(Copy.Circle.shareKhatmah)
                .simultaneousGesture(TapGesture().onEnded { Analytics.track(.inviteShared, ["kind": "khatmah"]) })
            } else {
                // Its place is kept, so nothing under it moves when the picture is ready.
                Button {} label: { label }
                    .disabled(true)
            }
        }
        .task {
            let h = model.hijriToday
            card = KhatmahShareCard.render(title: title, line: line,
                                           date: "\(h.day.ar) \(ArabicDate.monthName(h.month, genitive: true)) \(h.year.ar)",
                                           moment: model.skyMoment(system: systemScheme))
        }
    }
}
