import SwiftUI
import WirdCore

/// A finished khatmah as a picture to send (WhatsApp, a status): the house at the hour it was
/// finished, its door open and every window lit, the words in its sky and the app's name on its
/// ground. A family's has everyone in it, on the sand before their door. No numbers and no invitation: it is someone's
/// khatmah, not an advert. Under each name, the parts they read, as families write it in their group.
struct KhatmahShareCard: View {
    let title: String
    let line: String
    let date: String
    let moment: SkyMoment
    var people: [CircleMember] = []

    static let size = CGSize(width: 380, height: 475)       // 4:5

    @MainActor static func render(title: String, line: String, date: String, moment: SkyMoment, people: [CircleMember]) -> Image? {
        let card = KhatmahShareCard(title: title, line: line, date: date, moment: moment, people: people)
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "ar"))
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        return renderer.uiImage.map { Image(uiImage: $0) }
    }

    /// Five to a row with their names. Past ten the names would be too small to read, and the faces stand closer.
    private var named: Bool { people.count <= 10 }
    private var rows: [[CircleMember]] {
        let seats = named ? 5 : 8
        return stride(from: 0, to: people.count, by: seats).map { Array(people[$0..<min($0 + seats, people.count)]) }
    }

    var body: some View {
        let dark = moment.dominant.isDark, alone = people.isEmpty
        // On one line even at half its size a house's name is cut past some forty letters, and it can have sixty. Two
        // smaller lines take about the room of the one.
        let long = !alone && title.count > 40
        // No sun: the words stand in that sky.
        let sky: SkyMoment = { var m = moment; m.sun = nil; return m }()
        ZStack(alignment: .top) {
            if alone {
                SkyPainting(moment: sky, size: Self.size, doorOpen: true, lights: DayRecord.windows, fixed: true)
            } else {
                house(sky)
            }
            VStack(spacing: 0) {
                Text(title).font(Typo.display(long ? 22 : 38))
                    .multilineTextAlignment(.center).lineLimit(alone || long ? 2 : 1).minimumScaleFactor(0.5)
                Text(line).font(Typo.display(19, bold: false)).padding(.top, -4)
                    .multilineTextAlignment(.center)
                Text(date).font(Typo.ui(15, .medium)).opacity(0.85).padding(.top, 4)
                Spacer(minLength: 0)
                family.padding(.bottom, 6)
                Text(Copy.appName).font(Typo.display(18))
            }
            .foregroundStyle(Palette.ink)
            .shadow(color: (dark ? Color.black : Color.white).opacity(0.25), radius: 8)
            .padding(.top, alone ? 34 : rows.count > 1 ? 10 : 20).padding(.bottom, 12).padding(.horizontal, alone ? 28 : 12)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipped()
        .environment(\.colorScheme, dark ? .dark : .light)
        .dynamicTypeSize(.large)        // a picture's own type, whatever the phone's
    }

    /// The house a little smaller and higher, higher still for a second row of faces, and its ground going on under it.
    private func house(_ sky: SkyMoment) -> some View {
        let tall: CGFloat = 410, up: CGFloat = rows.count > 1 ? 66 : 0, strokes = tall * 0.86 - up
        return ZStack(alignment: .top) {
            LinearGradient(colors: GroundTone.ground(.house, at: moment).map { Color($0) }, startPoint: .leading, endPoint: .trailing)
                .environment(\.layoutDirection, .leftToRight)
            // The painting's strokes from edge to edge: fitted into what is left of the height, they drew a box behind the faces.
            Image(Art.groundSand).resizable().scaledToFill()
                .frame(width: Self.size.width, height: Self.size.height - strokes, alignment: .top).clipped()
                .blendMode(.softLight)
                .padding(.top, strokes)
            SkyPainting(moment: sky, size: CGSize(width: Self.size.width, height: tall), doorOpen: true, lights: DayRecord.windows, fixed: true)
                .meltsAway(from: 0.86)
                .offset(y: -up)
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .top)
    }

    private var family: some View {
        VStack(spacing: 4) {
            ForEach(rows, id: \.first?.id) { row in
                HStack(alignment: .top, spacing: named ? 5 : 7) {
                    ForEach(row) { person in
                        VStack(spacing: 3) {
                            Avatar(person, size: !named ? 36 : rows.count > 1 ? 44 : 52)
                            if named {
                                VStack(spacing: -1) {
                                    Text(person.name).font(Typo.ui(12, .bold))
                                    if let parts = person.finishedParts { Text(Copy.Circle.partsPictured(parts)).font(Typo.ui(11, .medium)).opacity(0.85) }
                                }
                                .lineLimit(1).minimumScaleFactor(0.7)
                                .frame(width: 66)
                            }
                        }
                    }
                }
            }
        }
    }
}

/// «مشاركة الختمة»: the picture is drawn once, off the main path, and the button waits for it.
struct KhatmahShareButton: View {
    @Environment(AppModel.self) private var model
    let title: String
    let line: String
    /// The family that finished it together.
    var people: [CircleMember] = []
    /// When it was finished, if that isn't now: someone may come to the family tab days later.
    var at: Date? = nil
    @State private var card: Image?

    private var label: some View {
        Label(Copy.Circle.shareKhatmah, systemImage: "square.and.arrow.up")
    }

    var body: some View {
        Group {
            if let card {
                ShareLink(item: card, preview: SharePreview(title, image: card)) {
                    label
                }
                .simultaneousGesture(TapGesture().onEnded { Analytics.track(.inviteShared, ["kind": "khatmah"]) })
            } else {
                // Its place is kept and its look, for the moment the picture takes: disabled, it came on dimmed and lit up.
                Button {} label: { label }
                    .allowsHitTesting(false)
            }
        }
        // Again when someone joins, or picks another name or face.
        .task(id: people.flatMap { [$0.name, $0.avatar ?? ""] } + ["\(at?.timeIntervalSince1970 ?? 0)"]) {
            let day = at.map { DayKey($0, timeZone: model.timeZone) } ?? model.civilToday
            let h = model.hijri.date(for: day)
            let then = !model.settings.skyFollowsTime ? nil : at.flatMap { at in model.prayerTimes(on: day).map { SkyMoment.at(at, times: $0) } }
            card = KhatmahShareCard.render(title: title, line: line,
                                           date: "\(h.day.ar) \(ArabicDate.monthName(h.month, genitive: true)) \(h.year.ar)",
                                           moment: then ?? model.skyMoment, people: people)
        }
    }
}
