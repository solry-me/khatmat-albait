import SwiftUI
import WirdCore

/// Home card during the last ten nights.
struct LastTenCard: View {
    @Environment(AppModel.self) private var model
    var open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(Palette.night)
                    Image(systemName: "moon.stars.fill").foregroundStyle(Color(hex: 0xFFE2B8))
                }
                .frame(width: 46, height: 46)
                VStack(alignment: .leading, spacing: 3) {
                    Text(Copy.LastTen.title).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                    Text(Copy.LastTen.dua).font(Typo.display(15, bold: false)).foregroundStyle(Palette.ink2).lineLimit(1)
                }
                Spacer(minLength: 0)
                let done = model.todayRecord.night.count
                Text("\(done.ar)/\(NightDeed.allCases.count.ar)").font(Typo.display(18)).foregroundStyle(Palette.dawn)
            }
            .card()
        }
        .buttonStyle(.plain)
    }
}

/// The last ten nights page: tonight's number, the du'a with its source, and a small checklist.
struct LastTenView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            SkyBackground(phase: .night).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 0) {
                    Capsule().fill(.white.opacity(0.3)).frame(width: 40, height: 5).padding(.top, 10)
                    if case let .ramadan(_, _, tonight?) = model.season {
                        Text(Copy.Season.night(tonight))
                            .font(Typo.display(44))
                            .foregroundStyle(Palette.onNight)
                            .padding(.top, 36)
                        if model.season.isOddLastTenNight {
                            Text(Copy.Season.maybeQadr)
                                .font(Typo.bodyBold)
                                .foregroundStyle(Color(hex: 0xFFE2B8))
                                .padding(.top, 2)
                        }
                    } else {
                        Text(Copy.LastTen.title).font(Typo.display(40)).foregroundStyle(Palette.onNight).padding(.top, 36)
                    }
                    lastTenBeads.padding(.top, 22)

                    VStack(spacing: 14) {
                        Text(Copy.LastTen.dua)
                            .font(Typo.display(30))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(Palette.onNight)
                            .lineSpacing(6)
                        Text(Copy.LastTen.duaSource)
                            .font(Typo.caption)
                            .foregroundStyle(Palette.onNight.opacity(0.6))
                    }
                    .padding(26)
                    .frame(maxWidth: .infinity)
                    .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(.white.opacity(0.12)))
                    .padding(.top, 30)

                    VStack(alignment: .leading, spacing: 12) {
                        Text(Copy.LastTen.checklistTitle).font(Typo.title).foregroundStyle(Palette.onNight)
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            ForEach(NightDeed.allCases, id: \.self) { deed in
                                let on = model.todayRecord.night.contains(deed)
                                Button { model.toggleNightDeed(deed) } label: {
                                    HStack {
                                        Image(systemName: on ? "checkmark.circle.fill" : "circle")
                                        Text(Copy.LastTen.deed(deed))
                                        Spacer()
                                    }
                                    .font(Typo.bodyBold)
                                    .foregroundStyle(on ? Palette.night : Palette.onNight)
                                    .padding(.horizontal, 16).frame(height: 52)
                                    .background(on ? Color(hex: 0xFFE2B8) : .white.opacity(0.07), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.top, 28)
                    .sensoryFeedback(.selection, trigger: model.todayRecord.night)
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.bottom, 40)
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDragIndicator(.hidden)
    }

    private var lastTenBeads: some View {
        let tonight: Int = { if case let .ramadan(_, _, t?) = model.season { return t } else { return 0 } }()
        return HStack(spacing: 8) {
            ForEach(21...30, id: \.self) { n in
                let odd = n % 2 == 1
                ZStack {
                    if odd {
                        StarShape().fill(n == tonight ? Color(hex: 0xFFE2B8) : (n < tonight ? .white.opacity(0.5) : .white.opacity(0.16)))
                    } else {
                        Circle().fill(n == tonight ? Color(hex: 0xFFE2B8) : (n < tonight ? .white.opacity(0.5) : .white.opacity(0.16)))
                            .padding(5)
                    }
                }
                .frame(width: 20, height: 20)
            }
        }
    }
}

/// After Ramadan: six fasts of Shawwal and a lighter wird so the habit continues.
struct ShawwalCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let year = model.hijriToday.year
        let done = model.state.shawwalFasts[year] ?? []
        VStack(alignment: .leading, spacing: 14) {
            Text(Copy.Shawwal.sixTitle).font(Typo.bodyBold).foregroundStyle(Palette.ink)
            HStack(spacing: 8) {
                ForEach(0..<6, id: \.self) { i in
                    let on = done.contains(i)
                    Button { model.toggleShawwalFast(i) } label: {
                        Text((i + 1).ar)
                            .font(Typo.display(18))
                            .foregroundStyle(on ? Palette.paper : Palette.ink2)
                            .frame(maxWidth: .infinity).frame(height: 44)
                            .background(on ? Palette.ink : Palette.paper, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Palette.line))
                    }
                    .buttonStyle(.plain)
                }
            }
            if model.state.goal.isKhatmah {
                Divider().overlay(Palette.line)
                Text(Copy.Shawwal.continueTitle).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                Text(Copy.Shawwal.continueBody).font(Typo.caption).foregroundStyle(Palette.ink2)
                Button(Copy.Shawwal.continueButton) { model.setGoal(.daily(pages: 5)) }
                    .buttonStyle(PrimaryButtonStyle())
            }
        }
        .card()
    }
}
