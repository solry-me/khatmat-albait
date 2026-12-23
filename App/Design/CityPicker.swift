import SwiftUI
import WirdCore

struct CityPicker: View {
    /// The city chosen now, if any: it carries the chosen tick.
    var current: String? = nil
    /// Finding the phone's own place, as the list's first row (settings; onboarding asks before it).
    var here: ((PrayerLocation) -> Void)? = nil
    var pick: (Cities.City) -> Void
    @State private var query = ""
    @State private var locator = LocationService()
    @State private var unknown = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScreenHeader(title: Copy.Onboarding.pickCity)
                .padding(.horizontal, Metrics.gutter).padding(.top, 22)
            // The app's placeholder ink (the system's grey prompt was unmeasured on the white field).
            TextField(text: $query, prompt: Text(Copy.Common.search).foregroundStyle(Palette.placeholder)) { Text(Copy.Common.search) }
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
            // The app's own group card and rows (dashed between), not the system list.
            ScrollViewReader { proxy in
                ScrollView {
                    let list = Cities.all.filter { query.isEmpty || $0.name.contains(query) }
                    GroupCard {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(list.enumerated()), id: \.element.id) { i, city in
                                if i > 0 { DashedDivider() }
                                Button { pick(city) } label: {
                                    ListRow(title: city.name, icon: { EmptyView() }) {
                                        if city.name == current { ListCheck(kind: .chosen) }
                                    }
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(city.name == current ? .isSelected : [])
                                .id(city.id)
                            }
                        }
                    }
                    .padding(.horizontal, Metrics.gutter)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
                // Opens at the city already chosen.
                .onAppear {
                    if let city = Cities.all.first(where: { $0.name == current }) { proxy.scrollTo(city.id, anchor: .center) }
                }
            }
        }
        .onDisappear { locator.cancel() }
        .speaks(unknown ? Copy.Onboarding.locationUnknown : nil)
        .plainPage()
        .environment(\.layoutDirection, .rightToLeft)
    }
}
