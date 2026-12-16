import SwiftUI

// The app's own tab bar: a matte paper tray with an ink outline and a hard edge (like the sticker
// cards), floating above the home indicator: اليوم and حلقتي in one tray (the selected one is a pill
// in saffron), and the mushaf as its own round button beside it. Icons are SF Symbols
// (filled), the one icon set used across the app. It replaces
// the system bar, whose iOS 26 Liquid Glass look clashes with the flat, tactile «نجد» language.

enum AppTab: Hashable, CaseIterable, Identifiable {
    case today, mushaf, circle, lock
    var id: Self { self }

    var title: String {
        switch self {
        case .today: return Copy.Home.tab
        case .mushaf: return Copy.Reader.tab
        case .circle: return Copy.Circle.tab
        case .lock: return Copy.Lock.tab
        }
    }

    /// The selected tab's pill: saffron for every tab, since saffron means "chosen". Per-tab
    /// colours clashed with their meanings elsewhere (sky closes, brick is settings, palm is done).
    var tint: Color { Palette.saffron }

    /// SF Symbols, filled, one weight everywhere.
    var symbol: String {
        switch self {
        case .today: return "house.fill"
        case .mushaf: return "book.closed.fill"
        case .circle: return "person.2.fill"
        case .lock: return "lock.fill"
        }
    }
}

/// اليوم, حلقتي and القفل share a paper tray; the mushaf, the app's main place, is its own round button
/// beside it. Nothing overlaps the tray, so its outline never crosses a button.
struct NajdTabBar: View {
    @Binding var selection: AppTab
    @Namespace private var ns
    @Environment(\.colorScheme) private var scheme

    /// Room the tray needs above the bottom safe area, used to inset each tab's content.
    static let reserved: CGFloat = 88

    var body: some View {
        let tray = RoundedRectangle(cornerRadius: 28, style: .continuous)
        HStack(spacing: 10) {
            HStack(spacing: 4) {
                // Owner's order: home, lock, family (then the round book beside the tray).
                item(.today)
                if FeatureFlags.lock { item(.lock) }
                item(.circle)
            }
            .padding(6)
            .background(tray.fill(Palette.card))
            .overlay(tray.strokeBorder(Palette.edge, lineWidth: 2))
            // The tray holds buttons but isn't one: at night it has no step (DARK.md), like the
            // cards; the round mushaf button beside it keeps its own.
            .background(tray.fill(Palette.lift).offset(y: scheme == .dark ? 0 : 3))
            mushafButton
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 6)
        .sensoryFeedback(.selection, trigger: selection)
    }

    /// The round mushaf button (no label: the book says it).
    private var mushafButton: some View {
        let on = selection == .mushaf
        return Button {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) { selection = .mushaf }
        } label: {
            Image(systemName: AppTab.mushaf.symbol)
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(on ? Palette.onAccent : Palette.ink)   // ink adapts on the dark tray
                .frame(width: 72, height: 72)
                .background(Circle().fill(on ? AppTab.mushaf.tint : Palette.card))
                .overlay(Circle().strokeBorder(on ? AppTab.mushaf.tint.edgeShade : Palette.edge, lineWidth: 2))
                .background(Circle().fill(on ? AppTab.mushaf.tint.stepShade : Palette.lift).offset(y: 3))
        }
        .buttonStyle(TabPressStyle())
        .accessibilityLabel(AppTab.mushaf.title)
        .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
    }

    private func item(_ tab: AppTab) -> some View {
        let on = selection == tab
        let pill = RoundedRectangle(cornerRadius: 22, style: .continuous)
        return Button {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) { selection = tab }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: tab.symbol)
                    .font(.system(size: 23, weight: .bold))
                    .frame(height: 26)
                Text(tab.title)
                    .font(Typo.ui(12, .bold))
                    .lineLimit(1)
            }
            .foregroundStyle(on ? Palette.onAccent : Palette.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 60)
            .background {
                if on {
                    pill.fill(tab.tint)
                        .overlay(pill.strokeBorder(tab.tint.edgeShade, lineWidth: 2))
                        .matchedGeometryEffect(id: "selected", in: ns)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(TabPressStyle())
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
    }
}

private struct TabPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(response: 0.18, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Small round paper button with the hard edge (header actions such as settings).
struct RoundStepButton: View {
    let symbol: String
    let label: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Palette.ink)
                .frame(width: 42, height: 42)
                .background(Circle().fill(Palette.card))
                .overlay(Circle().strokeBorder(Palette.edge, lineWidth: 2))
        }
        .buttonStyle(StepButtonStyle(radius: 21, lift: 2.5))
        .accessibilityLabel(label)
    }
}

/// Matte fade behind the floating tray so content dissolves into the page instead of showing
/// through around the bar.
struct TabBarFade: View {
    var color: Color
    var body: some View {
        // Tall enough to start well above the tray (it is measured from the screen's bottom edge,
        // home indicator included), so nothing scrolls out from under the tray's corners.
        LinearGradient(stops: [.init(color: color.opacity(0), location: 0),
                               .init(color: color.opacity(0.9), location: 0.07),
                               .init(color: color, location: 0.12)],
                       startPoint: .top, endPoint: .bottom)
            .frame(height: NajdTabBar.reserved + 44)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .ignoresSafeArea()
            .allowsHitTesting(false)
    }
}

extension View {
    /// Leaves room under a tab's content for the floating tray.
    func tabBarInset() -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: NajdTabBar.reserved) }
    }
}

// MARK: Sheets

extension View {
    /// Sheets sit on matte paper (not the system's translucent glass) with the card corner radius.
    /// Every sheet: its paper, rounded corners, and the handle at the top. It closes by swiping
    /// down; there's no ✕ (Hamza, 16 Dec 2026).
    func paperSheet(_ color: Color = Palette.sheet) -> some View {
        presentationBackground(color)
            .presentationCornerRadius(30)
            .presentationDragIndicator(.visible)
    }
}
