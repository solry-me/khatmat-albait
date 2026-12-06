import SwiftUI
import WirdCore

/// «سجلّك»: the last 30 days as 30 windows (lit when the wird was completed), plus totals.
/// The 30 windows and the current streak are free; the full record is a Plus tool.
struct RecordView: View {
    @Environment(AppModel.self) private var model
    @State private var paywall = false

    var body: some View {
        let days = model.state.recentDays(30, endingOn: model.today)
        let full = model.isPremium
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(Copy.Record.title).font(Typo.display(30)).foregroundStyle(Palette.ink)
                Text(Copy.Record.subtitle).font(Typo.caption).foregroundStyle(Palette.ink2).padding(.top, 2)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 10) {
                    ForEach(Array(days.enumerated()), id: \.offset) { _, entry in
                        let done = entry.record?.isComplete == true
                        let paused = model.state.pausedDays.contains(entry.day)
                        VStack(spacing: 3) {
                            Image(done ? Art.windowLit : Art.windowDark)
                                .resizable().scaledToFit()
                                .frame(height: 40)
                                .opacity(paused ? 0.35 : 1)
                                .shadow(color: done ? Color(hex: 0xFFD27A).opacity(0.8) : .clear, radius: 6)
                            Text(entry.day.day.ar)
                                .font(Typo.small)
                                .foregroundStyle(entry.day == model.today ? Palette.red : Palette.ink2)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(entry.day.description)
                        .accessibilityValue(done ? Copy.Common.done : "")
                    }
                }
                .padding(16)
                .background {
                    PlasterWall()
                    .clipShape(RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous))
                }
                .overlay(RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous).stroke(Palette.edge.opacity(0.85), lineWidth: 1.5))
                .padding(.top, 18)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    stat(Copy.Record.streak, model.streak.ar, locked: false)
                    stat(Copy.Record.longest, model.state.longestStreak().ar, locked: !full)
                    stat(Copy.Record.daysDone, model.state.days.values.filter(\.isComplete).count.ar, locked: !full)
                    stat(Copy.Record.pages, model.state.days.values.reduce(0) { $0 + $1.pages.count }.ar, locked: !full)
                    stat(Copy.Record.khatmahs, model.state.khatmahsCompleted.ar, locked: !full)
                    stat(Copy.Record.prayers, model.state.days.values.reduce(0) { $0 + $1.prayers.count }.ar, locked: !full)
                }
                .padding(.top, 18)

                if !full {
                    Button(Copy.Record.unlock) { paywall = true }
                        .buttonStyle(SecondaryButtonStyle())
                        .padding(.top, 18)
                }
            }
            .padding(22)
        }
        .scrollIndicators(.hidden)
        .environment(\.layoutDirection, .rightToLeft)
        .sheet(isPresented: $paywall) { PaywallView().paperSheet(Palette.night) }
    }

    private func stat(_ label: String, _ value: String, locked: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(Typo.small).foregroundStyle(Palette.ink2)
            if locked {
                TapeLabel(text: Copy.Paywall.plusShort, angle: -3).padding(.top, 6)
            } else {
                Text(value).font(Typo.display(26)).foregroundStyle(Palette.ink)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 62, alignment: .topLeading)
        .sticker(padding: 14, radius: 18, lift: 3)
    }
}
