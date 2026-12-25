#if LOCK      // App/Lock/AppLock.swift
import FamilyControls
import SwiftUI
import WirdCore

/// The lock, primed before iOS asks: what it does, what it never does, and that Apple asks twice.
/// Then Screen Time access, then the app picker.
struct LockStep: View {
    @Environment(AppModel.self) private var model
    var next: () -> Void
    @State private var picking = false
    @State private var draft = FamilyActivitySelection()
    @State private var selectionIssue: String?

    var body: some View {
        StepScaffold(title: Copy.Lock.stepTitle, subtitle: Copy.Lock.stepSubtitle,
                     primary: Copy.Lock.stepPrimary, secondary: Copy.Common.later,
                     onPrimary: { Task { await enable() } }, onSecondary: next) {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Copy.Lock.stepPoints, id: \.self) { point in
                        HStack(alignment: .top, spacing: 10) {
                            ListCheck(kind: .chosen).padding(.top, 3)
                            Text(point).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .panel(padding: 16)
                if let issue = selectionIssue ?? model.lock.lastError {
                    Text(issue).font(Typo.caption).foregroundStyle(Palette.red)
                }
                Label(Copy.Lock.stepNote, systemImage: "info.circle.fill")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.inkSoft)
            }
        }
        .familyActivityPicker(isPresented: $picking, selection: $draft)
        .speaks(selectionIssue ?? model.lock.lastError)
        .onChange(of: picking) { _, open in
            guard !open else { return }
            guard model.lock.choose(draft, premium: model.isPremium) else {
                model.settings.lockEnabled = false
                selectionIssue = Copy.Lock.selectionTooLarge
                return
            }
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
#endif
