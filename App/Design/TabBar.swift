import SwiftUI

// The app's own tab bar: a matte paper tray with an ink outline and a hard edge (like the sticker
// cards), floating above the home indicator. The selected tab is a pill in that tab's own colour
// that slides between three equal tabs; icons are SF Symbols (filled), the one icon set used across the app. It replaces
// the system bar, whose iOS 26 Liquid Glass look clashes with the flat, tactile «نجد» language.

enum AppTab: Hashable, CaseIterable, Identifiable {
    case today, mushaf, circle
    var id: Self { self }

    var title: String {
        switch self {
        case .today: return Copy.Home.title
        case .mushaf: return Copy.Reader.tab
        case .circle: return Copy.Circle.title
        }
    }

    /// The selected tab's pill: each tab keeps its own colour.
    var tint: Color {
        switch self {
        case .today: return Palette.saffron
        case .mushaf: return Color(hex: 0x8CC79F)      // soft palm
        case .circle: return Color(hex: 0xEE8B6E)      // door-red, softened
        }
    }

    /// SF Symbols, filled, one weight everywhere.
    var symbol: String {
        switch self {
        case .today: return "sun.horizon.fill"
        case .mushaf: return "book.closed.fill"
        case .circle: return "house.fill"
        }
    }
}

/// Three equal tabs in one paper tray. The selected tab is a saffron step that slides between
/// them. Nothing rises out of or overlaps the tray, so its outline never crosses a button.
struct NajdTabBar: View {
    @Binding var selection: AppTab
    @Namespace private var ns

    /// Room the tray needs above the bottom safe area, used to inset each tab's content.
    static let reserved: CGFloat = 88

    var body: some View {
        let tray = RoundedRectangle(cornerRadius: 28, style: .continuous)
        HStack(spacing: 4) {
            ForEach(AppTab.allCases) { tab in item(tab) }
        }
        .padding(6)
        .background(tray.fill(Palette.card))
        .overlay(tray.strokeBorder(Palette.edge, lineWidth: 2))
        .background(tray.fill(Palette.edge).offset(y: 3))
        .padding(.horizontal, 24)
        .padding(.bottom, 6)
        .sensoryFeedback(.selection, trigger: selection)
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
                        .overlay(pill.strokeBorder(Palette.edge, lineWidth: 2))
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
                               .init(color: color.opacity(0.95), location: 0.14),
                               .init(color: color, location: 0.3)],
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
    func paperSheet(_ color: Color = Palette.paper) -> some View {
        presentationBackground(color)
            .presentationCornerRadius(30)
    }
}
