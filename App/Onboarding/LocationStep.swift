import SwiftUI
import WirdCore

/// Where you are, for the prayer times: two large ways to say it and nothing else. The strip of prayers it
/// used to show (Makkah's, before anyone had chosen) looked like the question already answered (owner, 23
/// Dec 2026: "it wasnt clear what this wanted").
struct LocationStep: View {
    @Environment(AppModel.self) private var model
    var next: () -> Void
    @State private var picking = false
    @State private var locator = LocationService()
    /// The phone couldn't say where it is: the cities that open instead say why they came.
    @State private var unknown = false

    var body: some View {
        let chosen = model.settings.location?.cityName, failed = unknown
        StepScaffold(title: Copy.Onboarding.locationTitle, subtitle: Copy.Onboarding.locationBody) {
            VStack(spacing: 14) {
                way(symbol: "location.fill", title: Copy.Onboarding.useMyLocation, line: unknown ? Copy.Onboarding.locationUnknown : Copy.Onboarding.useMyLocationLine,
                    leads: true, busy: locator.locating) {
                    unknown = false
                    locator.locate { fix in
                        guard let fix else { unknown = true; picking = true; return }
                        model.settings.location = fix
                        next()
                    }
                }
                .disabled(locator.locating)
                way(symbol: "magnifyingglass", title: Copy.Onboarding.pickCity, line: chosen ?? Copy.Onboarding.pickCityLine,
                    leads: false, busy: false) {
                    locator.cancel()
                    unknown = false
                    picking = true
                }
            }
        }
        .onDisappear { locator.cancel() }
        .speaks(locator.locating ? Copy.Settings.locating : nil)
        .sheet(isPresented: $picking) {
            CityPicker(current: chosen, insteadOfHere: failed) { city in
                locator.cancel()
                model.settings.location = city.location
                picking = false
                next()
            }
            .paperSheet()
        }
    }

    /// The first in the main button's saffron: it is the quick answer.
    private func way(symbol: String, title: String, line: String, leads: Bool, busy: Bool,
                     action: @escaping () -> Void) -> some View {
        let ink = leads ? Palette.onAccent : Palette.ink
        return Button(action: action) {
            HStack(spacing: 16) {
                Group {
                    if busy { ProgressView().tint(ink) } else {
                        Image(systemName: symbol).font(.system(size: 23, weight: .bold)).foregroundStyle(ink)
                            .accessibilityHidden(true)
                    }
                }
                .frame(width: 56, height: 56)
                .background(leads ? Palette.onAccent.opacity(0.1) : Palette.well, in: Circle())
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(Typo.display(22)).foregroundStyle(ink)
                    Text(line).font(Typo.ui(14)).foregroundStyle(ink.opacity(leads ? 0.85 : 0.8))
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward").font(.system(size: 15, weight: .bold)).foregroundStyle(ink.opacity(0.8))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 18).padding(.vertical, 20)
            .background {
                if leads { RoundedRectangle(cornerRadius: 30, style: .continuous).fill(Palette.saffron) }
            }
            .modifier(OptionalFrost(on: !leads))
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatPressStyle())
    }
}

private struct OptionalFrost: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        if on { content.frosted(radius: 30) } else { content }
    }
}
