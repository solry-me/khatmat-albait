import SwiftUI
import UIKit

/// What VoiceOver is told when the screen changes away from its focus. Nothing here shows, and nothing runs
/// while VoiceOver is off: no one else's page may move for it.
@MainActor
enum VoiceOver {
    /// A line that has just appeared, said aloud. A moment late: said at once, the pressed button's own answer
    /// talks over it.
    /// `first`: said to its end before anything the focus moves to (today's reading done, as the next verse
    /// comes forward).
    static func say(_ words: String?, first: Bool = false) {
        guard let words, !words.isEmpty else { return }
        let line = first ? NSAttributedString(string: words, attributes: [
            .accessibilitySpeechAnnouncementPriority: UIAccessibilityPriority.high.rawValue]) : NSAttributedString(string: words)
        later(0.3) { UIAccessibility.post(notification: .announcement, argument: line) }
    }

    /// Whoever goes from one thing to the next, by ear or with a switch, needs it to be where it was, and for longer.
    static var orSwitchControl: Bool { UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning }

    /// How long an undo that leaves by itself stays.
    static var undoStays: TimeInterval { orSwitchControl ? 60 : 10 }

    /// Another page has taken this one's place without a sheet: VoiceOver starts again at its top.
    static func screenChanged() {
        later { UIAccessibility.post(notification: .screenChanged, argument: nil) }
    }

    /// Moves the focus once a list or a step has settled: sent to something still on its way in, it is lost.
    static func later(_ seconds: Double = 0.6, _ move: @escaping () -> Void) {
        guard UIAccessibility.isVoiceOverRunning else { return }
        Task {
            try? await Task.sleep(for: .seconds(seconds))
            move()
        }
    }
}

extension View {
    /// Says a message when it changes (an error, «نُسخ الرمز»): it appears somewhere else than under the button
    /// that was pressed, and to someone who can't see it the press did nothing.
    func speaks(_ message: String?) -> some View {
        onChange(of: message) { _, words in VoiceOver.say(words) }
    }

    /// VoiceOver's own way back, a Z drawn with two fingers: the same as the page's back button.
    func goesBack(_ back: @escaping () -> Void) -> some View {
        accessibilityElement(children: .contain).accessibilityAction(.escape, back)
    }
}

/// A sheet closes with its handle and has no ✕, so nothing in it was called «إغلاق»: its title offers that as an
/// action, for VoiceOver and Switch Control. Nothing shows. On a page that isn't a sheet, or while a sheet is
/// busy, there is no action.
struct ClosesSheet: ViewModifier {
    var offered = true
    @Environment(\.isPresented) private var isPresented
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        content.accessibilityActions {
            if offered && isPresented && isEnabled {
                Button(Copy.Common.close) { dismiss() }
            }
        }
    }
}
