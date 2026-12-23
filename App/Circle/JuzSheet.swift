import SwiftUI
import WirdCore

/// Tapping a window: which juz it is, whose it is, and what I can do with it.
struct JuzSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let circle: ReadingCircle
    let juz: Int
    var read: (Int) -> Void
    @State private var openedRound: Int?
    @State private var confirmingPaper = false
    /// The relative named when «أتولّى هذا الجزء» asked to move their part.
    @State private var transferFrom: CircleMember?
    /// The content's own height, so the sheet stops where the content does.
    @State private var fitHeight: CGFloat = 450

    var body: some View {
        // Re-read the slot from the live circle so the sheet updates after an action.
        let live = model.circles.circles.first { $0.id == circle.id } ?? circle
        let slot = live.khatmah.first { $0.juz == juz } ?? JuzSlot(juz: juz, memberID: nil, done: false)
        let me = model.circles.myID
        let owner = live.members.firstIndex { $0.id == slot.memberID }
        let pages = model.quran.pages(inJuz: juz)
        VStack(alignment: .leading, spacing: 14) {
            ScreenHeader(title: Copy.Reader.juz(juz), subtitle: Copy.Circle.pageRange(pages.lowerBound, pages.upperBound))
            HStack(spacing: 8) {
                if let owner {
                    let m = live.members[owner]
                    Avatar(name: m.name, kind: m.avatar.flatMap(AvatarKind.init(rawValue:)), size: 26, ring: nil)
                    Text(m.id == me ? Copy.Circle.yours : Copy.Circle.with(m.name)).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                } else {
                    Text(Copy.Circle.legendFree).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                }
                Spacer()
                // Done is a fact, said in words with iOS's bare check at the row's end: no palm pill
                // (CONSISTENCY.md: done and chosen wear no badge).
                if slot.done {
                    HStack(spacing: 5) {
                        NoteLine(text: Copy.Circle.legendRead, color: Palette.inkSoft)
                        ListCheck(kind: .done)
                    }
                }
            }
            if !live.code.isEmpty && !model.circles.sharesProgress(live.id) {
                Text(Copy.Circle.sharingPaused).font(Typo.small).foregroundStyle(Palette.inkSoft)
            } else if live.khatmahsCompleted != (openedRound ?? circle.khatmahsCompleted) {
                Text(Copy.Circle.completed).font(Typo.bodyBold).foregroundStyle(Palette.ink)
            } else if slot.memberID == me {
                if slot.done {
                    Button(Copy.Circle.undo) { model.circles.undoJuz(juz, in: live.id, quran: model.quran) }
                        .buttonStyle(SecondaryButtonStyle())
                } else {
                    // Three real buttons, strongest first: read it, say it's read, give it back.
                    Button(Copy.Circle.readJuz) {
                        read(model.prepareFamilyReading(juz: juz, in: live))
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    Button(Copy.Circle.markJuzRead) { markPaper() }
                        .buttonStyle(SecondaryButtonStyle())
                        .confirmationDialog(Copy.Circle.finishRoundTitle, isPresented: $confirmingPaper,
                                            titleVisibility: .visible) {
                            Button(Copy.Circle.confirmPaper) { markPaper(confirmed: true) }
                            Button(Copy.Common.cancel, role: .cancel) {}
                        }
                    Button(Copy.Circle.release) { model.circles.releaseJuz(juz, in: live.id, round: shownRound) }
                        .buttonStyle(QuietButtonStyle())
                        .frame(maxWidth: .infinity)
                    Text(Copy.Circle.autoNote).font(Typo.small).foregroundStyle(Palette.inkSoft)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                }
            } else if !slot.done {
                // A part someone holds names them and asks first; a free one is simply taken.
                let holder = owner.map { live.members[$0] }
                Button(Copy.Circle.take) {
                    if let holder { transferFrom = holder }
                    else { model.circles.takeJuz(juz, in: live.id, from: slot.memberID, round: shownRound) }
                }
                .buttonStyle(PrimaryButtonStyle())
                .confirmationDialog(transferFrom.map { _ in Copy.Circle.transferTitle(juz) } ?? Copy.Circle.take,
                                    isPresented: Binding(get: { transferFrom != nil }, set: { if !$0 { transferFrom = nil } }),
                                    titleVisibility: .visible, presenting: transferFrom) { from in
                    // The round on screen when it was confirmed travels with it (r37 #2).
                    Button(Copy.Circle.transferConfirm) { model.circles.takeJuz(juz, in: live.id, from: from.id, round: shownRound) }
                    Button(Copy.Common.cancel, role: .cancel) {}
                } message: { from in
                    Text(Copy.Circle.transferHolder(from.name))
                }
                // inkSoft, not ink2: the sheet's face is the sky wash, where grey ink2 measured
                // about 3:1 on the afternoon's peach (autoNote above already uses it).
                // Only a part someone holds needs a word: a free one said «الجزء من نصيبك» before it was.
                if let holder {
                    Text(Copy.Circle.transferNote(holder.name))
                        .font(Typo.small).foregroundStyle(Palette.inkSoft)
                }
            }
        }
        .onAppear { if openedRound == nil { openedRound = circle.khatmahsCompleted } }
        .task {
            guard ScreenshotMode.screen == "juz-transfer" else { return }
            try? await Task.sleep(for: .milliseconds(1200))
            if let i = circle.members.firstIndex(where: { $0.id == circle.khatmah.first { $0.juz == juz }?.memberID }) {
                transferFrom = circle.members[i]
            }
        }
        .padding(22)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { fitHeight = $0 }
        .scrollIfTooTall()
        // As tall as what it says (owner, 20 Dec 2026: a fixed 450 pt left a bland gap between the
        // part's facts and its buttons). No painting: it rises over the majlis already on screen.
        .presentationDetents([.height(min(max(fitHeight, 280), 640)), .large])
        .environment(\.layoutDirection, .rightToLeft)
    }

    /// The round this sheet was opened in: a move confirmed here applies to that round only.
    private var shownRound: Int { openedRound ?? circle.khatmahsCompleted }

    private func markPaper(confirmed: Bool = false) {
        // A refresh while the dialog is open may have changed the owner or started another round.
        guard let live = model.circles.circles.first(where: { $0.id == circle.id }),
              live.khatmahsCompleted == (openedRound ?? circle.khatmahsCompleted),
              live.code.isEmpty || model.circles.sharesProgress(live.id),
              let slot = live.khatmah.first(where: { $0.juz == juz }),
              slot.memberID == model.circles.myID, !slot.done else { return }
        if !confirmed && live.juzDoneCount == Quran.juzCount - 1 {
            confirmingPaper = true
            return
        }
        model.circles.setJuzDone(juz, in: live.id, done: true)
        dismiss()
    }
}
