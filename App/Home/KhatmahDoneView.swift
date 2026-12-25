import SwiftUI
import WirdCore

/// The whole mushaf finished: Home's own house at this hour, its door swinging open and every window lit.
/// Only for that. A day's reading done had this page too, and it stopped people who wanted to read on (owner,
/// 24 Dec 2026: "its quite annoying, if someone wants to keep reading let them").
struct KhatmahDoneView: View {
    @Environment(AppModel.self) private var model
    /// Stay where you were (the reader).
    var dismiss: () -> Void
    /// Go to Home, where the door now stands open.
    var goHome: () -> Void = {}
    /// On to the mushaf, at al-Fatiha.
    var beginAgain: () -> Void = {}

    @AccessibilityFocusState private var headingFocused: Bool
    @State private var opened = false
    /// Only the page: its house and words come once it covers the mushaf, and go before it lifts off Home. (All of it at
    /// once, the house stood half drawn over the last verses, and then over Home's own house.)
    @State private var bare = true
    /// The words and both buttons, measured, so the house takes only the height they leave.
    @State private var wordsHeight: CGFloat = 280
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let moment = model.skyMoment
        let dark = moment.dominant.isDark
        GeometryReader { geo in
            if typeSize.isAccessibilitySize {
                // Large text: the words and both exits scroll under a fixed half-width house, with
                // nothing measured (r39 #2). Measuring the words to size the house inside a scroll
                // view never settled at AX sizes: the screen stayed blank.
                ScrollView {
                    VStack(spacing: 0) {
                        painting(moment, geo: geo, house: geo.size.width * 0.5)
                        words.padding(.top, 12)
                    }
                    .pullsNoFurther()
                }
                .scrollClipDisabled()   // Let the sky reach behind the status bar.
            } else {
                VStack(spacing: 0) {
                    // Up to 0.98 × width; on a short phone it gives way so the last button stays
                    // on screen (on an SE it sat below the edge, r59).
                    let house = min(geo.size.width * 0.98, max(geo.size.width * 0.5, geo.size.height - wordsHeight - 12))
                    painting(moment, geo: geo, house: house)
                    Spacer(minLength: 12)
                    words.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { wordsHeight = $0 }
                }
            }
        }
        .opacity(bare ? 0 : 1)
        .paintedPage()
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        // VoiceOver's own way back, a Z drawn with two fingers.
        .accessibilityAction(.escape) { leave() }
        .environment(\.colorScheme, dark ? .dark : .light)
        .sensoryFeedback(.success, trigger: opened)
        .onAppear {
            withAnimation(.easeOut(duration: 0.4).delay(0.35)) { bare = false }
            withAnimation(.easeInOut(duration: 1.2).delay(0.6)) {
                opened = true
            } completion: {
                if model.khatmahJustDone { headingFocused = true }
            }
        }
    }

    /// Off to `place`, or back to where you were.
    private func leave(to place: @escaping () -> Void = {}) {
        guard !bare else { return }
        withAnimation(.easeIn(duration: 0.15)) { bare = true }
        // By the clock, not by the animation's own word that it has ended: were that lost (the app sent away at that
        // moment), an empty page would stand there with no way out.
        Task {
            try? await Task.sleep(for: .milliseconds(160))
            place()
            dismiss()
        }
    }

    /// The house as on Home (bottom-aligned, the sky giving way at the top), every window lit.
    private func painting(_ moment: SkyMoment, geo: GeometryProxy, house: CGFloat) -> some View {
        SkyPainting(moment: moment,
                    size: CGSize(width: geo.size.width, height: geo.safeAreaInsets.top + house),
                    doorOpen: opened, lights: DayRecord.windows)
            .animation(.easeInOut(duration: 1.4).delay(0.6), value: opened)
            .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.86),
                                         .init(color: .clear, location: 1)],
                                 startPoint: .top, endPoint: .bottom))
            // One flat picture (as `PrayerSky`): while the page fades, the sun stood in a dark square of its own.
            .compositingGroup()
            .overlay(alignment: .top) { SkyAbove(moment: moment) }
            .background(alignment: .top) {
                GroundFall(painting: .house, moment: moment, from: (geo.safeAreaInsets.top + house) * 0.86, reach: 360)
            }
            .padding(.top, -geo.safeAreaInsets.top)
    }

    /// What was finished, the streak and the apps opening, then the two ways on.
    private var words: some View {
        VStack(spacing: 0) {
            Text(Copy.Reader.khatmahDone)
                .font(Typo.display(36))
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($headingFocused)
                .foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(Copy.Reader.khatmahBody)
                .font(Typo.display(20, bold: false))
                .foregroundStyle(Palette.ink.opacity(0.8))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
            // The streak, and the apps opening, said in words (no pills: a saffron pill read as a
            // second button; the owner, 18 Dec 2026).
            VStack(spacing: 4) {
                if model.streak > 1 { NoteLine(text: Copy.Home.streak(model.streak), color: Palette.ink.opacity(0.8)) }
                if FeatureFlags.lock && model.settings.lockEnabled && !model.lock.shieldsUp {
                    NoteLine(text: Copy.Home.unlockedNote, color: Palette.ink.opacity(0.8))
                }
            }
            .padding(.top, 14)
            // Closure first: Home, where the door is now open. Reading on is the quiet choice.
            Button(Copy.Reader.toHome) { leave(to: goHome) }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.top, 26)
            // Worth telling the family about.
            KhatmahShareButton(title: Copy.Circle.cardTitle, line: Copy.Circle.cardLine)
                .buttonStyle(SecondaryButtonStyle())
                .padding(.top, 10)
            Button(Copy.Reader.newKhatmah) { leave(to: beginAgain) }
                .buttonStyle(QuietButtonStyle())
                .padding(.top, 4)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
        .opacity(opened ? 1 : 0)
        // The words rise into place; with Reduce Motion they only fade in.
        .offset(y: opened || reduceMotion ? 0 : 20)
        // Not before they can be read: this page comes over the button that finished the mushaf, and a second press there
        // left it unseen.
        .settlesFirst(opened, for: 1150)
    }
}
