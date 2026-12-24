import SwiftUI
import WirdCore

struct CityPicker: View {
    /// The city chosen now, if any: it carries the chosen tick.
    var current: String? = nil
    /// Finding the phone's own place, as the list's first row (settings; onboarding asks before it).
    var here: ((PrayerLocation) -> Void)? = nil
    /// Opened because the phone couldn't say where it is.
    var insteadOfHere = false
    var pick: (Cities.City) -> Void
    @State private var query = ""
    @State private var locator = LocationService()
    @State private var unknown = false

    var body: some View {
        // However the hamza, the tāʾ or the alef is typed, as in the mushaf's index.
        let wanted = QuranSearch.plain(query)
        let list = Cities.all.filter { wanted.isEmpty || QuranSearch.plain($0.name).contains(wanted) }
        VStack(alignment: .leading, spacing: 12) {
            ScreenHeader(title: Copy.Onboarding.pickCity, subtitle: insteadOfHere ? Copy.Onboarding.locationUnknown : nil)
                .padding(.horizontal, Metrics.gutter).padding(.top, 22)
            // The app's placeholder ink (the system's grey prompt was unmeasured on the white field).
            TextField(text: $query, prompt: Text(Copy.Common.search).foregroundStyle(Palette.placeholder)) { Text(Copy.Common.search) }
                .accessibilityLabel(Copy.Common.search)
                .font(Typo.body)
                .padding(14)
                .frosted(radius: 24)
                .padding(.horizontal, Metrics.gutter)
            if let here, query.isEmpty {
                GroupCard {
                    ActionRow(symbol: "location.fill", title: locator.locating ? Copy.Settings.locating : Copy.Onboarding.useMyLocation,
                              subtitle: unknown ? Copy.Onboarding.locationUnknown : nil) {
                        unknown = false
                        locator.locate { fix in if let fix { here(fix) } else { unknown = true } }
                    }
                    .disabled(locator.locating)
                }
                .padding(.horizontal, Metrics.gutter)
            }
            if list.isEmpty {
                NoteLine(text: Copy.Onboarding.cityNothing, color: Palette.inkSoft)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, Metrics.gutter).padding(.top, 20)
            }
            // The app's own group card and rows (dashed between), not the system list.
            ScrollViewReader { proxy in
                ScrollView {
                    // Forty rows, all of them made: a lazy list only guessed how far down the chosen one is.
                    GroupCard {
                        ForEach(Array(list.enumerated()), id: \.element.id) { i, city in
                            if i > 0 { DashedDivider() }
                            Button {
                                locator.cancel()        // its answer could still come, over this one
                                pick(city)
                            } label: {
                                ListRow(title: city.name, icon: { EmptyView() }) {
                                    if city.name == current { ListCheck(kind: .chosen) }
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(city.name == current ? .isSelected : [])
                            .id(city.id)
                        }
                    }
                    .padding(.horizontal, Metrics.gutter)
                    .padding(.bottom, 24)
                    .opacity(list.isEmpty ? 0 : 1)       // never an empty card
                }
                .scrollIndicators(.hidden)
                // Opens at the city already chosen.
                .onAppear {
                    if let city = Cities.all.first(where: { $0.name == current }) { proxy.scrollTo(city.id, anchor: .center) }
                }
            }
        }
        .onDisappear { locator.cancel() }
        // Typing takes the row of the phone's own place away; its answer closed the list in the middle of a word.
        .onChange(of: query) { _, now in if !now.isEmpty { locator.cancel() } }
        .speaks(unknown ? Copy.Onboarding.locationUnknown : nil)
        .speaks(list.isEmpty ? Copy.Onboarding.cityNothing : nil)
        .plainPage()
        .environment(\.layoutDirection, .rightToLeft)
    }
}
