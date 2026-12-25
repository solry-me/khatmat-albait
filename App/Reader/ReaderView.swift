import SwiftUI
import WirdCore

/// The Mushaf tab: verse cards by default (swipe to mark read), or whole mushaf pages, chosen in
/// the reader settings.
struct ReaderView: View {
    @Environment(AppModel.self) private var model
    /// «العودة إلى العائلة»: the house this part belongs to.
    var openFamily: () -> Void = {}
    @State private var showSettings = false
    /// The suras open in the reader when its settings were opened: their read verses are the ones listed.
    @State private var suras: [Int] = []

    @State private var focus = ReadingFocus()
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    private var night: Bool { model.isMushafNight }

    /// Not on a day of rest, which has no goal to have reached.
    private var dayDone: Bool { model.isWirdDone && !model.isPausedToday }

    var body: some View {
        Group {
            switch model.look.layout {
            case .verses: VerseReader(night: night, focus: focus, openFamily: openFamily, openSettings: openSettings)
            case .pages: PageReader(night: night, focus: focus, openFamily: openFamily, openSettings: openSettings)
            }
        }
        .toolbarVisibility(focus.on ? .hidden : .visible, for: .tabBar)
        // iOS's own bar at the foot lay across a line of the Quran; it comes back at a touch.
        .persistentSystemOverlays(focus.on ? .hidden : .automatic)
        // Opened somewhere else, or with something to say: the card is where that is read.
        .onChange(of: model.readerJump) { _, _ in focus.show() }
        .onChange(of: model.readerPartChange) { _, change in if change != nil { focus.show() } }
        .onChange(of: model.look.layout) { _, _ in focus.show() }
        .onChange(of: voiceOver) { _, on in if on { focus.show() } }
        // Today's reading done is felt, said and shown at the screen's edge, and nothing stands in the way of reading on.
        .overlay { DayDoneMark(focus: focus) }
        .onChange(of: dayDone) { _, now in
            guard now else { return }
            focus.dayDone()
            VoiceOver.say(Copy.Home.wirdDone, first: true)
        }
        .onReceive(NotificationCenter.default.publisher(for: UIAccessibility.switchControlStatusDidChangeNotification)) { _ in
            if UIAccessibility.isSwitchControlRunning { focus.show() }
        }
        .onDisappear { focus.show() }
        // A sync may move the open part to someone else or finish the household's khatmah. The page stays where it is,
        // the reader says what changed and offers the way back (`FamilyPartNotice`).
        .id(model.readerPart)
        .modifier(StaysAwake(activity: [model.readerPage, model.readerMarks.count, model.readerJump]))
        .plainPage(dark: night)
        .sheet(isPresented: $showSettings) { ReaderSettingsSheet(suras: suras).paperSheet() }
        .onChange(of: Smoothness.Hand.shared.readerSettings) { _, open in showSettings = open }
        .task {
            // "reader-focus", "reader-dark-pages-focus": the words alone, once the page has been scrolled to its place.
            guard ScreenshotMode.screen?.contains("-focus") == true else { return }
            try? await Task.sleep(for: .milliseconds(2600))
            focus.toggle()
            // "reader-pages-last-focus-done": and then the day's last page is read.
            guard ScreenshotMode.screen?.contains("-focus-done") == true else { return }
            try? await Task.sleep(for: .milliseconds(1200))
            model.markRead(page: model.readerPage)
        }
        .task { if let screen = ScreenshotMode.screen, screen.hasPrefix("reader"), screen.contains("-settings") || screen == "reader-verses" { showSettings = true } }
    }

    private func openSettings(_ suras: [Int]) {
        self.suras = suras
        showSettings = true
    }
}
