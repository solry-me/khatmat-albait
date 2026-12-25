import SwiftUI
import WirdCore

/// The whole mushaf finished: a page comes up whole over it, Home's own house at this hour, and its door swings open with
/// every window lit. Only for that: a day's reading done has no page, or it stops whoever wants to read on.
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
    /// The words and both buttons, measured, so the house takes only the height they leave.
    @State private var wordsHeight: CGFloat = 280
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let moment = model.skyMoment
        let dark = moment.dominant.isDark
        GeometryReader { geo in
            if typeSize.isAccessibilitySize {
                // Large text: the words and both exits scroll under a fixed half-width house, with nothing measured:
                // measuring the words to size the house inside a scroll view never settles at these sizes, and the
                // screen stays blank.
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
                    // Up to 0.98 × width; on a short phone it gives way so the last button stays on screen.
                    let house = min(geo.size.width * 0.98, max(geo.size.width * 0.5, geo.size.height - wordsHeight - 12))
                    painting(moment, geo: geo, house: house)
                    Spacer(minLength: 12)
                    words.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { wordsHeight = $0 }
                }
            }
        }
        .paintedPage(.house, at: model.skyMoment)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        // VoiceOver's own way back, a Z drawn with two fingers.
        .accessibilityAction(.escape) { leave() }
        .environment(\.colorScheme, dark ? .dark : .light)
        .sensoryFeedback(.success, trigger: opened)
        .onAppear {
            // Once the page has come up and stands.
            withAnimation(.easeInOut(duration: 1.2).delay(0.7)) {
                opened = true
            } completion: {
                if model.khatmahJustDone { headingFocused = true }
            }
        }
    }

    /// Off to `place`, or back to where you were: it is under this page as the page goes down.
    private func leave(to place: () -> Void = {}) {
        place()
        dismiss()
    }

    /// The house as on Home (bottom-aligned, the sky giving way at the top), every window lit.
    private func painting(_ moment: SkyMoment, geo: GeometryProxy, house: CGFloat) -> some View {
        SkyPainting(moment: moment,
                    size: CGSize(width: geo.size.width, height: geo.safeAreaInsets.top + house),
                    doorOpen: opened, lights: DayRecord.windows)
            .animation(.easeInOut(duration: 1.4).delay(0.6), value: opened)
            .meltsAway(from: 0.86)
            // One flat picture (as `PrayerSky`): while the page fades, the sun stood in a dark square of its own.
            .compositingGroup()
            .overlay(alignment: .top) { SkyAbove(moment: moment) }
            .background(alignment: .top) {
                GroundFall(painting: .house, moment: moment, from: (geo.safeAreaInsets.top + house) * 0.86, reach: 360)
            }
            .padding(.top, -geo.safeAreaInsets.top)
    }

    /// What was finished, then the ways on.
    private var words: some View {
        VStack(spacing: 0) {
            Text(Copy.Reader.khatmahDone)
                .font(Typo.display(36))
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($headingFocused)
                .foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            // Closure first: Home, where the door is now open. Reading on is the quiet choice.
            Button(Copy.Reader.toHome) { leave(to: goHome) }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.top, 26)
            // Worth telling the family about.
            KhatmahShareButton(title: Copy.Circle.cardTitle, line: Copy.Circle.cardLine)
                .buttonStyle(SecondaryButtonStyle())
                .padding(.top, Metrics.buttonGap)
            Button(Copy.Reader.newKhatmah) { leave(to: beginAgain) }
                .buttonStyle(QuietButtonStyle())
                .padding(.top, 4)
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.bottom, 16)
        .opacity(opened ? 1 : 0)
        // The words rise into place; with Reduce Motion they only fade in.
        .offset(y: opened || reduceMotion ? 0 : 20)
        // Not before they can be read: this page comes over the button that finished the mushaf, and a second press there
        // left it unseen.
        .settlesFirst(opened, for: 1150)
    }
}
