#if LOCK      // App/Lock/AppLock.swift
import FamilyControls
import SwiftUI
import WirdCore

/// The lock, before iOS asks: what it does, as its own page shows it, what it never locks, and that Apple asks twice.
/// Then Screen Time access, then the app picker.
struct LockStep: View {
    @Environment(AppModel.self) private var model
    var next: () -> Void
    @State private var picking = false
    @State private var draft = FamilyActivitySelection()
    @State private var selectionIssue: String?

    var body: some View {
        StepScaffold(title: Copy.Lock.stepTitle,
                     primary: Copy.Lock.stepPrimary, secondary: Copy.Common.later,
                     onPrimary: { Task { await enable() } }, onSecondary: next, fills: true) {
            VStack(spacing: 16) {
                LockPicture()
                Text(selectionIssue ?? model.lock.lastError ?? Copy.Lock.stepNote)
                    .font(Typo.body).foregroundStyle(Palette.inkSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
            }
        }
        .familyActivityPicker(isPresented: $picking, selection: $draft)
        .speaks(selectionIssue ?? model.lock.lastError)
        .onChange(of: picking) { _, open in
            guard !open else { return }
            model.lock.choose(draft)
            guard model.lock.chosenCount > 0 else {
                model.settings.lockEnabled = false
                selectionIssue = Copy.Lock.selectionEmpty
                return
            }
            model.settings.lockEnabled = true
            model.syncLock()
            Analytics.track(.lockEnabled)
            next()
        }
    }

    private func enable() async {
        selectionIssue = nil
        guard model.lock.live else {
            model.settings.lockEnabled = true
            model.syncLock()
            next()
            return
        }
        await model.lock.requestAccess()
        if model.lock.access == .approved {
            draft = model.lock.selection
            picking = true
        } else {
            model.settings.lockEnabled = false
            selectionIssue = Copy.Lock.accessFailed
        }
    }
}

/// The lock's wall in a frame, playing its day; as the reminders' step has the phone's lock screen.
private struct LockPicture: View {
    @State private var read = LockDay.begun
    @State private var clear = false
    @Environment(\.shortStep) private var short
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { g in
            // What there is no height for goes from its sky.
            let side = max(g.size.width, g.size.height), disc = side * 0.32
            AppsInTheWall(moment: .still(scheme == .dark ? .isha : .asr), clear: clear, side: side)
                .overlay(alignment: .top) {
                    LockRing(progress: read, clear: clear, size: disc).padding(.top, side * AppsInTheWall.heart - disc / 2)
                }
                .frame(width: g.size.width, height: g.size.height, alignment: .bottom)
        }
        .frame(maxWidth: .infinity, minHeight: short ? 200 : 280, maxHeight: 370)
        .clipShape(RoundedRectangle(cornerRadius: 40, style: .continuous))
        .modifier(CardShadow())
        .accessibilityHidden(true)
        .task { await LockDay.play(read: $read, clear: $clear) }
    }
}
#endif
