import SwiftUI

// One thing in another's place.

extension AnyTransition {
    /// One after the other in the same place, never both at once: what goes is gone before what comes is there. (They
    /// lay half transparent over each other; owner, 25 Dec 2026: "you can see the bad parts clearly if you look at it
    /// frame by frame".)
    static var inTurn: AnyTransition { inTurn(after: 0.16) }

    /// The same, coming later: something else has to be out of the way first.
    static func inTurn(after wait: Double) -> AnyTransition {
        .asymmetric(insertion: .opacity.animation(.easeOut(duration: 0.24).delay(wait)), removal: .opacity.animation(.easeIn(duration: 0.12)))
    }
}

extension Animation {
    /// What closes up behind something that goes `inTurn` waits until it has gone, and never slides over it.
    var onceGone: Animation { delay(0.12) }
}

extension View {
    /// Words that change where they stand: the old ones go, then the new ones come. Left to itself, iOS fades the one
    /// through the other whenever the change is part of a movement. (`contentTransition(.identity)` where they answer
    /// every press: there they change at once.)
    func takesTurns(_ words: some Hashable, at alignment: Alignment = .center) -> some View {
        ZStack(alignment: alignment) { self.id(words).transition(.inTurn) }
    }
}

extension View {
    /// For a page or a button that changes in place: for a moment after `value` does, it answers no touch. What comes
    /// stands where the finger still is, and the second tap of a double press on «بدء الوقفة» was «أنهيتُ صلاتي».
    func settlesFirst(_ value: some Equatable, for milliseconds: Int = 500) -> some View {
        modifier(SettlesFirst(value: value, milliseconds: milliseconds))
    }
}

private struct SettlesFirst<Value: Equatable>: ViewModifier {
    let value: Value
    let milliseconds: Int
    @State private var settling = false

    func body(content: Content) -> some View {
        content
            // Something over it, there only for that moment: `allowsHitTesting(true)` made iOS 27 say that nothing
            // under it can be touched (24 Dec 2026).
            .overlay {
                if settling { Color.clear.contentShape(Rectangle()).onTapGesture {}.accessibilityHidden(true) }
            }
            .onChange(of: value) { settling = true }
            .task(id: settling) {
                guard settling else { return }
                try? await Task.sleep(for: .milliseconds(milliseconds))
                if !Task.isCancelled { settling = false }
            }
    }
}
