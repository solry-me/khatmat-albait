import SwiftUI

/// The screen's one main action: a capsule of saffron-stained Liquid Glass (Apple's prominent glass),
/// dark words on it. The glass flexes and lights up under the finger.
struct PrimaryButtonStyle: ButtonStyle {
    var fill: Color = Palette.saffron
    var height: CGFloat = 56
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .font(Typo.display(18))
            .foregroundStyle(Palette.onAccent)
            .padding(.top, 2)       // Baloo sits high in its line box
            // A floor, not a fixed height: with large text the words wrap and the capsule grows
            // with them instead of spilling over its edges. At the default size nothing changes.
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
            .frame(minHeight: height)
            .contentShape(Capsule())
            .glassSurface(in: Capsule(), tint: fill)
            // Disabled looked exactly like ready (r44: «الانضمام» before any code was typed).
            .opacity(isEnabled ? 1 : 0.45)
            .modifier(PressGive(pressed: pressed))
            .sensoryFeedback(.impact(weight: .light), trigger: pressed) { _, new in new }
    }
}

/// A second action beside the main one: sand-stained Liquid Glass (`Palette.control`) with ink words.
/// Clear glass couldn't be seen on a white card or on the page.
struct SecondaryButtonStyle: ButtonStyle {
    var height: CGFloat = 54
    /// False for a small pill that hugs its words (Home's way into the last ten nights).
    var fullWidth = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typo.display(17))
            .foregroundStyle(Palette.ink)
            .padding(.top, 2)
            // A floor, not a fixed height, so large text grows the capsule (as PrimaryButtonStyle).
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            // Never under Apple's 44 pt touch target (Last Ten's pill asked for 36).
            .frame(minHeight: max(44, height))
            .contentShape(Capsule())
            .glassSurface(in: Capsule(), tint: Palette.control)
            .modifier(PressGive(pressed: configuration.isPressed))
    }
}

/// Before iOS 26 the glass can't answer the finger, so the control gives a little instead.
struct PressGive: ViewModifier {
    let pressed: Bool
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
        } else {
            content
                .scaleEffect(pressed ? 0.97 : 1)
                .animation(.spring(response: 0.18, dampingFraction: 0.7), value: pressed)
        }
    }
}

/// A choice among a few (pause length, which prayers): sand glass capsules, the chosen one stained saffron. Put a row of them in a `GlassGroup` so
/// the stain slides between them.
struct ChoiceChipStyle: ButtonStyle {
    var on: Bool
    /// iOS's Differentiate Without Color: the chosen chip also wears a bare check, since saffron
    /// and sand are only 1.5:1 apart by day (r39 #14).
    @Environment(\.accessibilityDifferentiateWithoutColor) private var withoutColour

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            if on && withoutColour {
                Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy))
                    .accessibilityHidden(true)
            }
            configuration.label
        }
            .foregroundStyle(on ? Palette.onAccent : Palette.ink)
            // Four or five share a row, so a long word at a large text size shrinks a little rather
            // than end in «…».
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 44)       // Apple's minimum touch target
            .contentShape(Capsule())
            .glassSurface(in: Capsule(), tint: on ? Palette.saffron : Palette.control)
            .modifier(PressGive(pressed: configuration.isPressed))
            .accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct QuietButtonStyle: ButtonStyle {
    /// Ink under the main action, on the wash's deep foot; `Palette.redInk` when it removes
    /// something (a member, at the end of their row), as an action row would be.
    var color: Color = Palette.ink

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typo.bodyBold)
            .foregroundStyle(color)
            .padding(.vertical, 10)
            // The whole line answers the finger, at least 44 pt each way: only the letters did, and
            // a short word («تجاوُز») was 31 pt wide (r39 #16).
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// Something small you tap in the content (a prayer, − and + beside its pages): it gives under the finger.
struct TileButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(response: 0.18, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// A toggle that lies flat (the deeds of the night, the six fasts): it only gives a little when pressed.
struct FlatPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.18, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Back, at the top of a flow (onboarding, the pause): a round glass button with the chevron, the
/// same everywhere. Sheets have none; they close with their handle (`paperSheet`).
struct BackTile: View {
    var action: () -> Void

    var body: some View {
        // Points right: "back" in Arabic.
        GlassIconButton(symbol: "chevron.right", label: Copy.Common.back, action: action)
    }
}
