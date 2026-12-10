import SwiftUI
import WirdCore

/// Home card during the last ten nights.
struct LastTenCard: View {
    @Environment(AppModel.self) private var model
    var open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: 14) {
                // Room for the lantern that hangs into the card from above.
                Color.clear.frame(width: 50, height: 52)
                VStack(alignment: .leading, spacing: 4) {
                    Text(Copy.LastTen.title).font(Typo.display(17)).foregroundStyle(Palette.ink)
                    Text(Copy.LastTen.dua).font(Typo.naskh(15)).foregroundStyle(Palette.ink2).lineLimit(1)
                }
                Spacer(minLength: 0)
                let done = model.todayRecord.night.count
                Text(verbatim: "\(done.ar)/\(NightDeed.allCases.count.ar)")
                    .font(Typo.display(15)).foregroundStyle(Palette.edge)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Palette.saffron, in: Capsule())
                    .overlay(Capsule().stroke(Palette.edge, lineWidth: 2))
            }
            .sticker(padding: 12, fill: Palette.card)
            .overlay(alignment: .topLeading) {
                Image(Art.cutLantern).resizable().scaledToFit()
                    .frame(width: 64)
                    .padding(.leading, 10)
                    .offset(y: -30)
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(.plain)
    }
}

/// The last ten nights page: tonight's number, the du'a with its source, and a small checklist.
struct LastTenView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ZStack(alignment: .bottom) {
                    Image(Art.lastTen).resizable().scaledToFill()
                        .frame(height: 330).frame(maxWidth: .infinity).clipped()
                    LinearGradient(colors: [.clear, Palette.night], startPoint: .center, endPoint: .bottom)
                    VStack(spacing: 6) {
                        if case let .ramadan(_, _, tonight?) = model.season {
                            Text(Copy.Season.night(tonight)).font(Typo.display(42)).foregroundStyle(Palette.onNight)
                            if model.season.isOddLastTenNight {
                                Badge(text: Copy.Season.maybeQadr, icon: "sparkles")
                            }
                        } else {
                            Text(Copy.LastTen.title).font(Typo.display(38)).foregroundStyle(Palette.onNight)
                        }
                    }
                    .padding(.bottom, 14)
                }
                .frame(height: 330)

                VStack(spacing: 0) {
                    lastTenBeads.padding(.top, 8)

                    VStack(spacing: 12) {
                        Text(Copy.LastTen.dua)
                            .font(Typo.naskh(30))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(Palette.onNight)
                            .lineSpacing(6)
                        Text(Copy.LastTen.duaSource)
                            .font(Typo.caption)
                            .foregroundStyle(Palette.onNight.opacity(0.6))
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity)
                    .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(Palette.saffron.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])))
                    .padding(.top, 24)

                    VStack(alignment: .leading, spacing: 12) {
                        Text(Copy.LastTen.checklistTitle).font(Typo.display(18)).foregroundStyle(Palette.onNight)
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 12) {
                            ForEach(NightDeed.allCases, id: \.self) { deed in
                                let on = model.todayRecord.night.contains(deed)
                                Button { model.toggleNightDeed(deed) } label: {
                                    HStack {
                                        Image(systemName: on ? "checkmark.circle.fill" : "circle.dashed")
                                        Text(Copy.LastTen.deed(deed))
                                        Spacer()
                                    }
                                    .font(Typo.bodyBold)
                                    .foregroundStyle(on ? Palette.onAccent : Palette.onNight)
                                    .padding(.horizontal, 16).frame(height: 52)
                                    // Opaque, so the raised edge underneath doesn't show through.
                                    .background(on ? Palette.saffron : Color(hex: 0x23253A),
                                                in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(on ? Palette.edge : Palette.onNight.opacity(0.35),
                                                      style: StrokeStyle(lineWidth: 1.5, dash: on ? [] : [5, 4])))
                                }
                                .buttonStyle(StepButtonStyle())
                            }
                        }
                    }
                    .padding(.top, 26)
                    .sensoryFeedback(.selection, trigger: model.todayRecord.night)
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.bottom, 40)
            }
        }
        .scrollIndicators(.hidden)
        .background(Palette.night.ignoresSafeArea())
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDragIndicator(.visible)
    }

    private var lastTenBeads: some View {
        let tonight: Int = { if case let .ramadan(_, _, t?) = model.season { return t } else { return 0 } }()
        return HStack(spacing: 8) {
            ForEach(21...30, id: \.self) { n in
                let lit = n == tonight
                let past = n < tonight
                ZStack {
                    if n % 2 == 1 {
                        StarShape().fill(lit ? Palette.saffron : (past ? .white.opacity(0.5) : .white.opacity(0.14)))
                    } else {
                        Circle().fill(lit ? Palette.saffron : (past ? .white.opacity(0.5) : .white.opacity(0.14))).padding(5)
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
            Text(Copy.Shawwal.sixTitle).font(Typo.display(17)).foregroundStyle(Palette.ink)
                .padding(.top, 14)
                .padding(.trailing, 100)
            HStack(spacing: 8) {
                ForEach(0..<6, id: \.self) { i in
                    let on = done.contains(i)
                    Button { model.toggleShawwalFast(i) } label: {
                        Text((i + 1).ar)
                            .font(Typo.display(17))
                            .foregroundStyle(on ? Palette.edge : Palette.ink2)
                            .frame(maxWidth: .infinity).frame(height: 44)
                            .background(on ? Palette.saffron : Palette.paper, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(on ? Palette.edge : Palette.ink3, style: StrokeStyle(lineWidth: 1.5, dash: on ? [] : [5, 4])))
                    }
                    .buttonStyle(StepButtonStyle(radius: 14))
                }
            }
            if model.state.goal.isKhatmah {
                Text(Copy.Shawwal.continueTitle).font(Typo.display(16)).foregroundStyle(Palette.ink).padding(.top, 4)
                Text(Copy.Shawwal.continueBody).font(Typo.caption).foregroundStyle(Palette.ink2)
                Button(Copy.Shawwal.continueButton) { model.setGoal(.daily(pages: 5)) }
                    .buttonStyle(PrimaryButtonStyle())
            }
        }
        .sticker(padding: 12)
        .overlay(alignment: .topLeading) { TapeLabel(text: Copy.Season.eidBody, angle: -3).padding(.leading, 14).offset(y: -10) }
        // Dates, a gift and a paper lantern sit on the card's corner.
        .overlay(alignment: .topTrailing) {
            Image(Art.cutEid).resizable().scaledToFit()
                .frame(width: 104)
                .padding(.trailing, 4)
                .offset(y: -44)
                .accessibilityHidden(true)
        }
    }
}
