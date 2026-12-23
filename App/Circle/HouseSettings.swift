import SwiftUI
import WirdCore

/// What «بيوتي» asks the family tab to do once house settings close.
enum HouseChoice: Equatable {
    case house(String), create, join
}

struct HouseSettingsSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let circleID: String
    var choose: (HouseChoice) -> Void = { _ in }
    @State private var paywall = false
    @State private var leaving = false
    @State private var rotating = false
    @State private var removing: CircleMember?
    @State private var busy = false

    var body: some View {
        let circle = model.circles.circles.first { $0.id == circleID }
        let owner = circle?.ownerID == model.circles.myID
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(title: Copy.Circle.settings, subtitle: circle?.name)
                if circle != nil { houses }
                if let circle {
                    // Rows in cards, like Settings (deleting your data is a row there too), not
                    // a lone full-width button on an empty sheet.
                    if owner {
                        GroupCard {
                            ActionRow(symbol: "arrow.triangle.2.circlepath", title: Copy.Circle.rotateCode) { rotating = true }
                        }
                        let others = circle.members.filter { $0.id != model.circles.myID }
                        if !others.isEmpty {
                            GroupCard {
                                ForEach(others) { member in
                                    ListRow(title: member.name) {
                                        Avatar(name: member.name, kind: member.avatar.flatMap(AvatarKind.init(rawValue:)), size: 36, ring: nil)
                                    } trailing: {
                                        // Red words: it removes someone (and asks first).
                                        Button(Copy.Circle.remove, role: .destructive) { removing = member }
                                            .buttonStyle(QuietButtonStyle(color: Palette.redInk))
                                            .accessibilityLabel(Copy.Circle.removeNamed(member.name))
                                    }
                                }
                            }
                        }
                    }
                    GroupCard {
                        ActionRow(symbol: "rectangle.portrait.and.arrow.right", title: Copy.Circle.leave,
                                  role: .destructive) { leaving = true }
                    }
                }
                if let error = model.circles.lastError { Text(error).font(Typo.small).foregroundStyle(Palette.inkSoft) }
            }
            .padding(24)
            .disabled(busy)
        }
        // The house from outside: at half height the family tab's majlis shows above the sheet, and
        // the same painting twice read as a mistake.
        .plainPage()
        .environment(\.layoutDirection, .rightToLeft)
        // Half height: «بيوتي» comes first, then this house's own rows.
        .presentationDetents(ScreenshotMode.screen?.hasPrefix("circle-houses") == true ? [.large] : [.medium, .large])
        .sheet(isPresented: $paywall) { PaywallView().plusSheet() }
        .confirmationDialog(Copy.Circle.leaveConfirm, isPresented: $leaving, titleVisibility: .visible) {
            Button(Copy.Circle.leave, role: .destructive) {
                if model.circles.leave(circleID) { dismiss() }
            }
        } message: { Text(Copy.Circle.leaveBody) }
        .confirmationDialog(Copy.Circle.rotateCode, isPresented: $rotating, titleVisibility: .visible) {
            Button(Copy.Circle.rotateCode) { perform { await model.circles.rotateCode(circleID) } }
        } message: { Text(Copy.Circle.rotateBody) }
        .confirmationDialog(removing.map { Copy.Circle.removeConfirm($0.name) } ?? Copy.Circle.remove,
                            isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), titleVisibility: .visible) {
            if let member = removing {
                Button(Copy.Circle.remove, role: .destructive) { perform { await model.circles.removeMember(member.id, from: circleID) } }
            }
        } message: { Text(Copy.Circle.removeBody) }
    }

    private func perform(_ work: @escaping @MainActor () async -> Void) {
        busy = true
        Task { await work(); busy = false }
    }

    /// «بيوتي»: every house this phone is in (the one on screen checked), then making another or
    /// joining one with a code. Free has one house, so a second opens Plus; Plus stops at ten.
    private var houses: some View {
        let premium = model.isPremium
        let canAdd = model.circles.canAddHouse(premium: premium)
        let note: String? = canAdd ? nil : (premium ? Copy.Circle.housesFull : Copy.Circle.housesFree)
        return GroupCard(title: Copy.Circle.houses, subtitle: note) {
            if model.circles.circles.count > 1 {
                ForEach(model.circles.circles) { house in
                    let shown = house.id == circleID
                    Button { choose(.house(house.id)) } label: {
                        // A plain list of names with iOS's check on the one shown, as a picker.
                        ListRow(title: house.name) {
                            EmptyView()
                        } trailing: {
                            if shown { ListCheck(kind: .chosen) }
                        }
                        .frame(minHeight: 44)
                    }
                    .buttonStyle(FlatPressStyle())
                    .disabled(shown)
                    .accessibilityValue(shown ? Copy.Circle.shownHouse : "")
                    .accessibilityAddTraits(shown ? .isSelected : [])
                    DashedDivider()
                }
            }
            addRow(symbol: "house", title: Copy.Circle.newHouse, canAdd: canAdd, premium: premium) { choose(.create) }
            DashedDivider()
            // «عندي رمز» always opens code entry: a code for a house you're already in is no new
            // house. The join sheet applies the limit once it knows (r37 #12).
            addRow(symbol: "key", title: Copy.Circle.joinButton, canAdd: true, premium: premium) { choose(.join) }
        }
    }

    /// A way to another house. Free at its one house: the row opens Plus. Plus at ten: faded.
    private func addRow(symbol: String, title: String, canAdd: Bool, premium: Bool, action: @escaping () -> Void) -> some View {
        Button {
            if canAdd { action() } else if !premium { paywall = true }
        } label: {
            ListRow(symbol: symbol, title: title) { Chevron() }
        }
        .buttonStyle(FlatPressStyle())
        .disabled(!canAdd && premium)
        .opacity(!canAdd && premium ? 0.45 : 1)
    }
}
