import QuartzCore
import SwiftUI
import UIKit
import WirdCore

/// How smooth the app is, measured by the app itself (`-screenshot smooth`): it goes through what a person does, one
/// thing at a time, and prints for each how long the main thread was held (a frame is 8 to 17 ms) and how many frames
/// were missed. No screenshot or swipe test can show that. `scripts/ci-smooth.sh` runs it on a simulator with an
/// optimised build and records where the time went; the same launch works on a phone (`devicectl … launch --console`).
@MainActor
final class Smoothness: NSObject {
    nonisolated static var isOn: Bool { ScreenshotMode.screen?.hasPrefix("smooth") == true }

    /// Opens what the measurement can't press.
    @MainActor @Observable final class Hand {
        static let shared = Hand()
        var readerSettings = false
        var plus = false
        var prices = false
    }

    private let model: AppModel
    private let go: (AppTab) -> Void
    private var link: CADisplayLink?
    private var observers: [CFRunLoopObserver] = []
    private var woke = CACurrentMediaTime()
    private var turns: [Double] = []
    private var lastFrame: CFTimeInterval?
    private var frames = 0, missed = 0
    /// The processor time the whole app had used when the step began.
    private var spent = 0.0, since = CACurrentMediaTime()
    private var eachFrame: (() -> Void)?

    init(model: AppModel, go: @escaping (AppTab) -> Void) {
        self.model = model
        self.go = go
    }

    func run() async {
        await rest(3)
        watch()
        say("| step | longest hold ms | held in all ms | frames missed | processor |")
        // One thing over and over until it is closed, for a profiler to look at. (Closed first, it leaves the
        // profiler nothing to read.)
        switch ScreenshotMode.screen {
        case "smooth-warm": return finish()
        case "smooth-verses", "smooth-pages":
            model.openPersonalReader(at: 10)
            model.look.layout = ScreenshotMode.screen == "smooth-pages" ? .pages : .verses
            go(.mushaf)
            await rest(1)
            Hand.shared.readerSettings = true
            await rest(1)
            while !Task.isCancelled {
                await step("theme to night", 0.6) { model.look.theme = .night }
                await step("theme to paper", 0.6) { model.look.theme = .paper }
            }
        case "smooth-sky":
            while !Task.isCancelled {
                await step("Home: sky by the phone", 1.6) { model.settings.followSky = false }
                await step("Home: sky by the hour", 1.6) { model.settings.followSky = true }
            }
        case "smooth-scroll":
            while !Task.isCancelled {
                await scroll("Home: scroll down", 500)
                await scroll("Home: scroll up", -500)
            }
        case "smooth-plus":
            // Opened, then left alone: the time held while nothing happens is what the page costs just by being there.
            go(.today)
            await rest(1)
            for n in 1...3 {
                await step("Plus opens, \(n)", 1.5) { Hand.shared.plus = true }
                await step("Plus left alone 3 s, \(n)", 3) {}
                await step("Plus slides to the prices, \(n)", 0.8) { Hand.shared.prices = true }
                await step("The prices left alone 3 s, \(n)", 3) {}
                await step("and back, \(n)", 0.8) { Hand.shared.prices = false }
                await step("Plus closes, \(n)", 1.2) { Hand.shared.plus = false }
                await step("Home left alone 3 s, \(n)", 3) {}
            }
            return finish()
        case "smooth-home":
            go(.today)
            while !Task.isCancelled { await step("Home left alone", 5) {} }
        case "smooth-rest":
            // What a screen costs while someone only looks at it: the battery's side of all that moves by itself.
            for n in 1...3 {
                for (tab, name) in [(AppTab.today, "Home"), (.circle, "the family"), (.mushaf, "the mushaf")] {
                    go(tab)
                    await rest(2)
                    await step("\(name) left alone, \(n)", 5) {}
                }
            }
            return finish()
        case "smooth-tabs":
            while !Task.isCancelled {
                await step("to the family", 1) { go(.circle) }
                await step("to the mushaf", 1) { go(.mushaf) }
                await step("to Home", 1) { go(.today) }
            }
        default: break
        }
        // The second time round everything has been drawn once: what is left is what it costs every time.
        for round in 1...2 {
            say("round \(round)")
            await mushaf(.verses)
            await mushaf(.pages)
            await screens()
        }
        timings()
        finish()
    }

    private func finish() {
        say("done")
        link?.invalidate()
        observers.forEach { CFRunLoopRemoveObserver(CFRunLoopGetMain(), $0, .commonModes) }
    }

    // MARK: What a person does

    private func mushaf(_ layout: AppSettings.ReaderLayout) async {
        let name = layout == .pages ? "pages" : "verses"
        model.openPersonalReader(at: 282)       // al-Isra, long and all of it still to read
        await step("\(name): layout") { model.look.layout = layout }
        await step("\(name): open the tab") { go(.mushaf) }
        // As a person does it: with the settings open, on whose switch it is chosen.
        Hand.shared.readerSettings = true
        await rest(1)
        for (theme, word) in [(AppSettings.ReaderTheme.night, "night"), (.paper, "paper"), (.night, "night again"), (.paper, "paper again")] {
            await step("\(name): theme to \(word)", 1) { Dissolve.over { model.look.theme = theme } }
        }
        Hand.shared.readerSettings = false
        await rest(0.8)
        let size = model.look.fontSize
        for more in [1.0, 2, 3] { await step("\(name): text size +\(Int(more))", 0.5) { model.look.fontSize = size + more } }
        model.look.fontSize = size
        await rest(0.6)
        await scroll("\(name): scroll down", 900)
        await scroll("\(name): scroll up", -900)
        if layout == .pages {
            for page in 283...286 { await step("pages: turn to \(page)") { model.readerPage = page } }
            await step("pages: mark one read") { model.markRead(page: model.readerPage) }
        } else {
            for ref in model.quran.verses(onPage: 282).prefix(3) {
                await step("verses: mark \(ref.aya) read") { withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { model.toggleVerse(ref) } }
            }
        }
    }

    private func screens() async {
        await step("to Home") { go(.today) }
        await scroll("Home: scroll down", 500)
        await scroll("Home: scroll up", -500)
        await step("Home: left alone") {}
        await step("Home: sky by the phone") { model.settings.followSky = false }
        await step("Home: sky by the hour", 1.7) { model.settings.followSky = true }
        await step("to the family") { go(.circle) }
        await scroll("family: scroll down", 700)
        await scroll("family: scroll up", -700)
        await step("to the mushaf") { go(.mushaf) }
    }

    /// Single pieces of work that happen on the main thread, on their own.
    private func timings() {
        time("page model") { _ = QuranPageModel(page: 10) }
        let refs = model.quran.verses(onPage: 10)
        let text = QuranVersesText(refs: refs, size: 25, night: false)
        let label = UILabel()
        label.numberOfLines = 0
        time("page text made") { label.attributedText = text.attributed() }
        time("page text laid out") {
            label.attributedText = text.attributed()
            _ = label.sizeThatFits(CGSize(width: 330, height: CGFloat.greatestFiniteMagnitude))
        }
        time("sura 2 sorted into read and unread") { _ = ReaderSection(2, model: model) }
        time("day refreshed") { model.refreshDay() }
        time("widgets' picture of the day") { _ = model.widgetSnapshot }
        time("settings saved") { model.storage.save(model.settings, as: "smooth-settings") }
        time("record saved") { model.storage.save(model.state, as: "smooth-wird") }
        let whole = Set((1...300).flatMap { model.quran.verses(onPage: $0) })
        time("half a khatmah's verses saved") { model.storage.save(whole, as: "smooth-verses") }
    }

    // MARK: Measuring

    private func watch() {
        let start = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.afterWaiting.rawValue, true, Int.min) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.woke = CACurrentMediaTime() }
        }
        // After Core Animation has committed, which it does as the loop is about to sleep.
        let end = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue, true, Int.max) { [weak self] _, _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.turns.append((CACurrentMediaTime() - self.woke) * 1000)
            }
        }
        for observer in [start, end].compactMap({ $0 }) {
            CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
            observers.append(observer)
        }
        let link = CADisplayLink(target: self, selector: #selector(frame))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    @objc private func frame(_ link: CADisplayLink) {
        if let lastFrame, link.duration > 0 { missed += max(0, Int(((link.timestamp - lastFrame) / link.duration).rounded()) - 1) }
        lastFrame = link.timestamp
        frames += 1
        eachFrame?()
    }

    private func step(_ name: String, _ seconds: Double = 0.9, _ act: () -> Void) async {
        begin()
        act()
        await rest(seconds)
        report(name)
        if seconds > 0.55 { await rest(0.3) }
    }

    private func begin() {
        turns = []
        frames = 0
        missed = 0
        lastFrame = nil
        woke = CACurrentMediaTime()
        since = woke
        spent = Self.processorTime()
    }

    private func report(_ name: String) {
        let share = (Self.processorTime() - spent) / max(0.001, CACurrentMediaTime() - since) * 100
        say(String(format: "| %@ | %.0f | %.0f | %d of %d | %.1f %% |", name, turns.max() ?? 0, turns.reduce(0, +), missed, frames + missed, share))
    }

    /// Seconds of processor time the app has used on all its threads.
    private static func processorTime() -> Double {
        var used = timespec()
        clock_gettime(CLOCK_PROCESS_CPUTIME_ID, &used)
        return Double(used.tv_sec) + Double(used.tv_nsec) / 1_000_000_000
    }

    /// The screen's own scroll view, moved a little every frame, as a finger would.
    private func scroll(_ name: String, _ points: CGFloat) async {
        guard let view = Self.longest() else { return say("| \(name) | nothing to scroll | | |") }
        let top = -view.adjustedContentInset.top
        let bottom = max(top, view.contentSize.height + view.adjustedContentInset.bottom - view.bounds.height)
        let from = view.contentOffset.y, count = 60
        var n = 0
        begin()
        eachFrame = {
            guard n < count else { return }
            n += 1
            view.contentOffset.y = min(bottom, max(top, from + points * CGFloat(n) / CGFloat(count)))
        }
        let until = CACurrentMediaTime() + 8
        while n < count, CACurrentMediaTime() < until { await rest(0.05) }
        eachFrame = nil
        report(name)
        await rest(0.4)
    }

    /// Screenshots only: "home-pulled", the page held pulled down past its top; "reader-pages-foot", its end;
    /// "home-foot-pulled", held pulled up past that.
    static func place(_ screen: String) async {
        // Once the page is there to be moved: on a slow build machine it wasn't yet.
        // (Verse by verse, a page is no longer than the screen.)
        let room: CGFloat = screen.hasPrefix("reader") ? -200 : 40
        var found = longest(over: room)
        for _ in 0..<40 where found == nil && screen.hasPrefix("reader") { try? await Task.sleep(for: .milliseconds(250)); found = longest(over: room) }
        guard let view = found ?? longest(over: -2000) else { return }
        let end = view.contentSize.height + view.adjustedContentInset.bottom - view.bounds.height
        let pulled: CGFloat = screen.hasSuffix("-pulled") ? PullResistance.page(finger: 600) : 0       // as far as a finger gets it
        let y: CGFloat
        if screen.contains("-foot") { y = end + pulled }
        else if pulled > 0 { y = -view.adjustedContentInset.top - pulled }
        else { y = min(end, view.contentOffset.y + 210) }
        view.setContentOffset(CGPoint(x: view.contentOffset.x, y: y), animated: false)
    }

    private static func longest(over room: CGFloat = 40) -> UIScrollView? {
        guard let window = UIApplication.shared.windowScenes.compactMap(\.keyWindow).first else { return nil }
        var found: [UIScrollView] = []
        func look(_ view: UIView) {
            guard !view.isHidden, view.alpha > 0.01 else { return }
            if let scroll = view as? UIScrollView, scroll.contentSize.height > scroll.bounds.height + room, scroll.bounds.width > 200,
               window.bounds.contains(scroll.convert(CGPoint(x: scroll.bounds.midX, y: scroll.bounds.midY), to: window)) { found.append(scroll) }
            view.subviews.forEach(look)
        }
        look(window)
        return found.max { $0.bounds.width * $0.bounds.height < $1.bounds.width * $1.bounds.height }
    }

    private func time(_ name: String, _ work: () -> Void) {
        let start = CACurrentMediaTime()
        for _ in 0..<10 { work() }
        say(String(format: "| %@ | %.1f | | |", name, (CACurrentMediaTime() - start) * 100))
    }

    private func rest(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }

    private func say(_ line: String) {
        print("SMOOTH \(line)")
        fflush(stdout)
    }
}
