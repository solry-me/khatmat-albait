import SwiftUI
import WirdCore

/// Choosing your picture. The chosen one stands on soft saffron frost, as a chosen OptionCard
/// does, its name in full ink and bold. It used to wear a saffron ring, the yellow outline the owner
/// rejected on every card and tile (18 Dec 2026). The others' names are softened ink, which holds
/// 4.5:1 on the sheet's wash (grey ink 2 measured 3.9:1).
/// The six painted faces as tiles, large: setup's «أيّ صورة تشبهك؟» and settings' «صورتك». The men over
/// the women, from the youngest to the eldest. The chosen tile fills, as a chosen option does.
struct FaceGrid: View {
    @Binding var selection: AvatarKind?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.shortStep) private var short
    /// iOS's Differentiate Without Colour: the chosen tile's fill is all that marks it.
    @Environment(\.accessibilityDifferentiateWithoutColor) private var withoutColour

    var body: some View {
        let rows: [[AvatarKind]] = typeSize.isAccessibilitySize
            ? [[.son, .daughter], [.baba, .mama], [.jadd, .jaddah]]
            : [[.son, .baba, .jadd], [.daughter, .mama, .jaddah]]
        VStack(spacing: 12) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 12) {
                    ForEach(row) { tile($0) }
                }
            }
        }
        // Its own height: offered less by setup's page, the names shrank instead of the space around them.
        .fixedSize(horizontal: false, vertical: true)
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func tile(_ kind: AvatarKind) -> some View {
        let chosen = selection == kind
        return Button { selection = kind } label: {
            VStack(spacing: 10) {
                Avatar(name: kind.label, kind: kind, size: short ? 70 : 84, ring: nil)
                HStack(spacing: 4) {
                    if chosen && withoutColour { ListCheck(kind: .chosen, size: 14) }
                    Text(kind.label).font(Typo.display(18)).foregroundStyle(Palette.ink)
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            .padding(.top, short ? 10 : 14).padding(.bottom, short ? 4 : 8)
            .frame(maxWidth: .infinity)
            .frosted(radius: 26, tint: chosen ? Palette.saffronSoft.opacity(0.85) : nil)
            .animation(.easeOut(duration: 0.15), value: chosen)
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatPressStyle())
        .accessibilityLabel(kind.label)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

/// «صورتك», from settings: a tap changes it here and in every house.
struct FaceSheet: View {
    @Environment(AppModel.self) private var model
    @State private var height: CGFloat = 470

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ScreenHeader(title: Copy.Settings.face, subtitle: Copy.Settings.faceHint)
                    .padding(.top, 22)
                FaceGrid(selection: Binding(get: { model.myFace }, set: { model.chooseFace($0) }))
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.bottom, 16)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .plainPage()
        .presentationDetents([.height(height)])
        .environment(\.layoutDirection, .rightToLeft)
    }
}

/// The same faces in one small row, inside a form that has more to ask.
struct AvatarPicker: View {
    /// Nil until one is picked; pressing the chosen one again takes it back.
    @Binding var selection: AvatarKind?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Six names across broke mid-word at the largest text: there it is setup's grid.
        if typeSize.isAccessibilitySize {
            FaceGrid(selection: Binding(get: { selection }, set: { selection = $0 == selection ? nil : $0 }))
        } else {
            row
        }
    }

    private var row: some View {
        HStack(spacing: 6) {
            ForEach(AvatarKind.allCases) { kind in
                let chosen = selection == kind
                Button { selection = chosen ? nil : kind } label: {
                    VStack(spacing: 4) {
                        Avatar(name: kind.label, kind: kind, size: 44, ring: nil)
                        Text(kind.label).font(chosen ? Typo.smallBold : Typo.small)
                            .foregroundStyle(chosen ? Palette.ink : Palette.inkSoft)
                    }
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity)
                    .background {
                        if chosen {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Palette.saffronSoft.opacity(0.85))
                        }
                    }
                    .contentShape(Rectangle())
                    .animation(.easeOut(duration: 0.15), value: chosen)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}
