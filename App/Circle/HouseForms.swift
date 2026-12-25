import SwiftUI
import WirdCore

struct CreateCircleSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var myName = ""
    @State private var dedication = ""
    /// Where a word was refused, until something is typed again.
    @State private var refused: Field?
    @State private var avatar: AvatarKind?
    /// Asked as the form opened: chosen, the faces left it as it closed.
    @State private var asksFace = false
    @State private var asksName = false

    private enum Field { case house, me, dedication }

    private var trimmedName: String { myName.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ScrollViewReader { page in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ScreenHeader(title: Copy.Circle.createTitle).padding(.bottom, 4)
                    FormField(label: Copy.Circle.nameLabel) { FieldBox(placeholder: Copy.Circle.namePlaceholder, text: $name, label: Copy.Circle.nameLabel) }
                        .id(Field.house)
                    if refused == .house { RefusedName() }
                    FormField(label: Copy.Circle.yourNameLabel) { FieldBox(placeholder: Copy.Circle.yourName, text: $myName, label: Copy.Circle.yourNameLabel) }
                        .id(Field.me)
                    if refused == .me { RefusedName() } else if asksName || trimmedName.isEmpty { NameHint(waits: trimmedName.isEmpty) }
                    // Already picked in setup, it isn't asked again (settings change it).
                    if asksFace {
                        FormField(label: Copy.Circle.avatarTitle, fieldSpeaks: false) { AvatarPicker(selection: $avatar) }
                    }
                    FormField(label: Copy.Circle.dedicationLabel) { FieldBox(placeholder: Copy.Circle.dedicationPlaceholder, text: $dedication, label: Copy.Circle.dedicationLabel) }
                        .id(Field.dedication)
                    if refused == .dedication { RefusedName(words: Copy.Circle.dedicationRefused) }
                    Text(Copy.Circle.privacy).font(Typo.small).foregroundStyle(Palette.inkSoft)
                    Button(Copy.Circle.createButton) {
                        if let field = refusedField {
                            refused = field
                            VoiceOver.say(field == .dedication ? Copy.Circle.dedicationRefused : Copy.Circle.nameRefused)
                            // The button is at the form's foot, and the house's name at its head.
                            withAnimation { page.scrollTo(field, anchor: .center) }
                            return
                        }
                        // The family sees this name. «أنت» is only ever the local label for oneself,
                        // so a blank name can't be sent as one (the button waits for a name).
                        let display = trimmedName
                        model.settings.displayName = display
                        model.circles.create(name: name.isEmpty ? Copy.Circle.defaultName : name,
                                             myName: display,
                                             avatar: avatar?.rawValue,
                                             dedication: dedication.isEmpty ? nil : dedication,
                                             premium: model.isPremium)
                        model.chooseFace(avatar)
                        model.reportToHouses()
                        dismiss()
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(trimmedName.isEmpty || refused != nil)
                    .padding(.top, 8)
                }
                .padding(24)
            }
        }
        .plainPage()
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDetents([.large])
        .onAppear {
            myName = model.settings.displayName
            avatar = model.myFace
            asksFace = avatar == nil
            asksName = myName.isEmpty
        }
        .onChange(of: [name, myName, dedication]) { _, _ in refused = nil }
    }

    /// Looked at when the button is pressed: a good name can begin with a bad word, and would be refused halfway.
    private var refusedField: Field? {
        if NameFilter.refuses(name, cutTo: CircleService.houseNameLimit) { return .house }
        if NameFilter.refuses(myName, cutTo: CircleService.memberNameLimit) { return .me }
        return NameFilter.refuses(dedication, cutTo: CircleService.dedicationLimit) ? .dedication : nil
    }
}

/// Under the field whose words were refused (`NameFilter`): nothing was saved or sent.
private struct RefusedName: View {
    var words = Copy.Circle.nameRefused

    var body: some View {
        // Ink, as the join form's sentences.
        Text(words).font(Typo.captionBold).foregroundStyle(Palette.ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, -6)
    }
}

/// Under an empty name field: why the main button waits, said once and quietly. Opened without a name, the form keeps
/// its place: everything under it jumped up at the first letter.
private struct NameHint: View {
    let waits: Bool

    var body: some View {
        Text(Copy.Circle.yourNameHint).font(Typo.small).foregroundStyle(Palette.inkSoft)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, -6)
            .opacity(waits ? 1 : 0).accessibilityHidden(!waits)
    }
}

/// A form field's name above it: it stays while you type, unlike a placeholder.
struct FormField<Field: View>: View {
    let label: String
    /// A text box has this for its own spoken name, and it isn't read twice; the faces have none.
    var fieldSpeaks = true
    @ViewBuilder var field: Field

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Softened ink: grey ink 2 measured 3.3–4.2:1 on the sheet's wash.
            Text(label).font(Typo.captionBold).foregroundStyle(Palette.inkSoft)
                .accessibilityHidden(fieldSpeaks)
            field
        }
    }
}

/// The one text box: card fill, control edge, an example as the placeholder. `label` is the field's
/// spoken name (its caption above): the example alone told VoiceOver «مثلًا: …» with no purpose
/// (r39 #17). Given outright: with an example of its own, iOS drops the box's label (iOS 26, 24 Dec 2026).
struct FieldBox: View {
    let placeholder: String
    @Binding var text: String
    var label: String? = nil

    var body: some View {
        TextField(text: $text, prompt: Text(placeholder).foregroundStyle(Palette.placeholder)) { Text(label ?? placeholder) }
            .accessibilityLabel(label ?? placeholder)
            .font(Typo.body)
            .padding(14)
            .frosted(radius: 18)
    }
}

struct JoinCircleSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Binding var pendingJoinCode: String?
    var onJoined: () -> Void = {}
    @State private var code = ""
    @State private var myName = ""
    /// The name was refused, until it is typed again.
    @State private var refused = false
    @State private var avatar: AvatarKind?
    /// As in the form for a new house.
    @State private var asksFace = false
    @State private var asksName = false
    @State private var joining = false
    /// Joining is taking its time: said, or the spinner alone looks stuck.
    @State private var slow = false
    @State private var message: String?
    /// A pasted sentence with no code in it: say so instead of leaving the button silently off.
    @State private var unreadablePaste = false
    @State private var paywall = false

    private static let nameField = "name"

    private var trimmedName: String { myName.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ScrollViewReader { page in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ScreenHeader(title: Copy.Circle.joinButton).padding(.bottom, 4)
                    FormField(label: Copy.Circle.codeLabel) {
                        TextField(text: Binding(
                            get: { Copy.Circle.formattedCode(code) },
                            set: { code = normalizedCode($0); unreadablePaste = InviteCode.isUnreadablePaste($0) }
                        ), prompt: Text(Copy.Circle.codePlaceholder).font(Typo.body).foregroundStyle(Palette.placeholder)) { Text(Copy.Circle.codeLabel) }
                            .accessibilityLabel(Copy.Circle.codeLabel)
                            // Text styles (footnote 13, title2 22) so the code scales with Dynamic Type.
                            .font(.system(.title2, design: .monospaced, weight: .bold))
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .multilineTextAlignment(.center)
                            .padding(14)
                            .frosted(radius: 18)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    if unreadablePaste { Text(Copy.Circle.codeUnreadable).font(Typo.captionBold).foregroundStyle(Palette.ink) }
                    FormField(label: Copy.Circle.yourNameLabel) { FieldBox(placeholder: Copy.Circle.yourName, text: $myName, label: Copy.Circle.yourNameLabel) }
                        .id(Self.nameField)
                    if refused { RefusedName() } else if asksName || trimmedName.isEmpty { NameHint(waits: trimmedName.isEmpty) }
                    // Already picked in setup, it isn't asked again (settings change it).
                    if asksFace {
                        FormField(label: Copy.Circle.avatarTitle, fieldSpeaks: false) { AvatarPicker(selection: $avatar) }
                    }
                    Text(Copy.Circle.privacy).font(Typo.small).foregroundStyle(Palette.inkSoft)
                    // A sentence is ink (GLASS.md): red measured 2.1–2.8:1 on the sheet's wash.
                    if let message = slow ? Copy.Circle.slowLine : message { Text(message).font(Typo.captionBold).foregroundStyle(Palette.ink) }
                    Button {
                        guard !NameFilter.refuses(myName, cutTo: CircleService.memberNameLimit) else {
                            refused = true
                            message = nil
                            VoiceOver.say(Copy.Circle.nameRefused)
                            // As in the form for a new house: at large text the faces stand between the two.
                            withAnimation { page.scrollTo(Self.nameField, anchor: .center) }
                            return
                        }
                        // A new house past the plan's limit: Free offers Plus; Plus at ten says so.
                        if model.circles.house(withCode: code) == nil && !model.circles.canAddHouse(premium: model.isPremium) {
                            if model.isPremium {
                                message = Copy.Circle.houseLimit
                                VoiceOver.say(message)
                            } else {
                                paywall = true
                            }
                            return
                        }
                        joining = true
                        Task {
                            // The family sees this name; «أنت» stays the local label for oneself.
                            let name = trimmedName
                            let ok = await model.circles.join(code: code, myName: name, avatar: avatar?.rawValue, premium: model.isPremium)
                            joining = false
                            if ok {
                                model.settings.displayName = name
                                model.chooseFace(avatar)
                                model.reportToHouses()
                                onJoined()
                                dismiss()
                            } else {
                                message = model.circles.lastError
                                // Each time: the same code tried again fails with the same words.
                                VoiceOver.say(message)
                            }
                        }
                    } label: {
                        if joining { ProgressView().tint(Palette.onAccent) } else { Text(Copy.Circle.joinAction) }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityLabel(Copy.Circle.joinAction)      // while the spinner stands for the word, too
                    .disabled(!InviteCode.isValid(code) || trimmedName.isEmpty || refused)
                    .padding(.top, 6)
                }
                .padding(24)
                .disabled(joining)
            }
        }
        .speaks(unreadablePaste ? Copy.Circle.codeUnreadable : slow ? Copy.Circle.slowLine : nil)
        .task(id: joining) {
            slow = false
            guard joining else { return }
            try? await Task.sleep(for: .seconds(6))
            if !Task.isCancelled { slow = true }
        }
        .plainPage()
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDetents([.large])
        .interactiveDismissDisabled(joining)
        .sheet(isPresented: $paywall) { PaywallView().plusSheet() }
        .onChange(of: myName) { _, _ in refused = false }
        .onChange(of: pendingJoinCode, initial: true) { _, incoming in
            guard let incoming else { return }
            code = normalizedCode(incoming)
            pendingJoinCode = nil
            message = nil
        }
        .onAppear {
            myName = model.settings.displayName
            avatar = model.myFace
            asksFace = avatar == nil
            asksName = myName.isEmpty
        }
    }

    /// The bare code, its link or the whole WhatsApp invitation all give the same eight characters.
    private func normalizedCode(_ input: String) -> String { InviteCode.extract(from: input) }
}
