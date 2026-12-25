import SwiftUI
import WirdCore

/// Where in these forms a word can be refused; the page then scrolls there.
private enum FormPlace { case house, me, dedication }

struct CreateCircleSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var me = Me()
    @State private var dedication = ""
    /// Where a word was refused, until something is typed again.
    @State private var refused: FormPlace?

    var body: some View {
        ScrollViewReader { page in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ScreenHeader(title: Copy.Circle.createTitle).onSheet(over: 14)
                    FormField(label: Copy.Circle.nameLabel) { FieldBox(placeholder: Copy.Circle.namePlaceholder, text: $name, label: Copy.Circle.nameLabel) }
                        .id(FormPlace.house)
                    if refused == .house { RefusedName() }
                    MyFields(me: $me, refused: refused == .me)
                    FormField(label: Copy.Circle.dedicationLabel) { FieldBox(placeholder: Copy.Circle.dedicationPlaceholder, text: $dedication, label: Copy.Circle.dedicationLabel) }
                        .id(FormPlace.dedication)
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
                        let display = me.trimmed
                        model.settings.displayName = display
                        model.circles.create(name: name.asName.isEmpty ? Copy.Circle.defaultName : name,
                                             myName: display,
                                             avatar: me.face?.rawValue,
                                             dedication: dedication.asName.isEmpty ? nil : dedication,
                                             premium: model.isPremium)
                        model.chooseFace(me.face)
                        model.reportToHouses()
                        dismiss()
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(me.trimmed.isEmpty || refused != nil)
                    .padding(.top, 8)
                }
                .sheetMargins()
            }
        }
        .plainPage()
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDetents([.large])
        .onAppear { me = Me(model) }
        .onChange(of: [name, me.name, dedication]) { _, _ in refused = nil }
    }

    /// Looked at when the button is pressed: a good name can begin with a bad word, and would be refused halfway.
    private var refusedField: FormPlace? {
        if NameFilter.refuses(name, cutTo: CircleService.houseNameLimit) { return .house }
        if NameFilter.refuses(me.name, cutTo: CircleService.memberNameLimit) { return .me }
        return NameFilter.refuses(dedication, cutTo: CircleService.dedicationLimit) ? .dedication : nil
    }
}

/// Who you are in a house, as the form has it.
private struct Me {
    var name = ""
    var face: AvatarKind?
    /// What was missing as the form opened. Asked for until it closes: once chosen the faces left the form on its way down,
    /// and everything under the name jumped up at its first letter.
    var asksName = false, asksFace = false

    init() {}
    @MainActor init(_ model: AppModel) {
        name = model.settings.displayName
        face = model.myFace
        asksName = name.isEmpty
        asksFace = face == nil
    }

    var trimmed: String { name.asName }
}

/// Your name and your face, the same in both forms.
private struct MyFields: View {
    @Binding var me: Me
    let refused: Bool

    var body: some View {
        FormField(label: Copy.Circle.yourNameLabel) { FieldBox(placeholder: Copy.Circle.yourName, text: $me.name, label: Copy.Circle.yourNameLabel) }
            .id(FormPlace.me)
        if refused { RefusedName() } else if me.asksName || me.trimmed.isEmpty { NameHint(waits: me.trimmed.isEmpty) }
        // Already picked in setup, it isn't asked again (settings change it).
        if me.asksFace {
            FormField(label: Copy.Circle.avatarTitle, fieldSpeaks: false) { AvatarPicker(selection: $me.face) }
        }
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

/// Under an empty name field: why the main button waits, said once and quietly.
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
/// spoken name (its caption above), given outright: beside an example iOS drops the box's own (iOS 26), and the example
/// alone told VoiceOver «مثلًا: …» with no purpose.
struct FieldBox: View {
    let placeholder: String
    @Binding var text: String
    let label: String

    var body: some View {
        TextField(text: $text, prompt: Text(placeholder).foregroundStyle(Palette.placeholder)) { Text(label) }
            .accessibilityLabel(label)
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
    /// What stands in the field: whatever is typed or pasted, until `take` has read it.
    @State private var typed = ""
    @State private var me = Me()
    /// The name was refused, until it is typed again.
    @State private var refused = false
    @State private var joining = false
    /// Joining is taking its time: said, or the spinner alone looks stuck.
    @State private var slow = false
    @State private var message: String?
    /// A pasted sentence with no code in it: say so instead of leaving the button silently off.
    @State private var unreadablePaste = false
    @State private var paywall = false

    var body: some View {
        ScrollViewReader { page in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ScreenHeader(title: Copy.Circle.joinButton).onSheet(over: 14)
                    FormField(label: Copy.Circle.codeLabel) {
                        TextField(text: $typed, prompt: Text(Copy.Circle.codePlaceholder).font(Typo.body).foregroundStyle(Palette.placeholder)) { Text(Copy.Circle.codeLabel) }
                            .onChange(of: typed) { _, now in if now != Copy.Circle.formattedCode(code) { take(now) } }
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
                    MyFields(me: $me, refused: refused)
                    Text(Copy.Circle.privacy).font(Typo.small).foregroundStyle(Palette.inkSoft)
                    // A sentence is ink (GLASS.md): red measured 2.1–2.8:1 on the sheet's wash.
                    if let message = slow ? Copy.Circle.slowLine : message { Text(message).font(Typo.captionBold).foregroundStyle(Palette.ink) }
                    Button {
                        guard !NameFilter.refuses(me.name, cutTo: CircleService.memberNameLimit) else {
                            refused = true
                            message = nil
                            VoiceOver.say(Copy.Circle.nameRefused)
                            // As in the form for a new house: at large text the faces stand between the two.
                            withAnimation { page.scrollTo(FormPlace.me, anchor: .center) }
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
                            let name = me.trimmed
                            let ok = await model.circles.join(code: code, myName: name, avatar: me.face?.rawValue, premium: model.isPremium)
                            joining = false
                            if ok {
                                model.settings.displayName = name
                                model.chooseFace(me.face)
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
                    .disabled(!InviteCode.isValid(code) || me.trimmed.isEmpty || refused)
                    .padding(.top, 6)
                }
                .sheetMargins()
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
        .onChange(of: me.name) { _, _ in refused = false }
        .onChange(of: pendingJoinCode, initial: true) { _, incoming in
            guard let incoming else { return }
            take(incoming)
            pendingJoinCode = nil
        }
        .onAppear { me = Me(model) }
    }

    /// The bare code, its link or the whole WhatsApp invitation all give the same eight characters, and the field shows
    /// those (`InviteCode.isSettled`). Done once the field has changed: rewritten by its binding, it sometimes went on
    /// showing the message, the end of its link in place of the code.
    private func take(_ input: String) {
        code = InviteCode.extract(from: input)
        typed = InviteCode.isSettled(code) ? Copy.Circle.formattedCode(code) : input
        unreadablePaste = InviteCode.isUnreadablePaste(input)
        message = nil       // it was about the code before this one
    }
}
