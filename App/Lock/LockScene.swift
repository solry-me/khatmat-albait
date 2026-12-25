#if LOCK      // App/Lock/AppLock.swift
import SwiftUI
import WirdCore

/// What the lock does, seen before a word is read: the front wall of Home's house at the hour it is, someone's apps in its
/// little windows behind frosted glass, and between them the lock in a ring that fills with the day's reading. Once it is
/// done the glass clears from the lock outwards, and they stand there sharp, at night with their lamps lit.
///
/// Home's own sky, wall and sand (scripts/build_wall.py), and its ground goes on under it as Home's does. (It was app icons
/// in colours of their own on bare paper: "the theme is inconsistent with our app", 26 Dec 2026.)
struct LockScene: View {
    let moment: SkyMoment
    /// How far the ring is, 0 to 1; nil where nothing is being waited for.
    let progress: Double?
    let clear: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Where the wall stands on the sand, of the painting's height, which is as tall as it is wide.
    static let foot: CGFloat = 0.92
    /// Where the merlons begin, under the sky.
    static let sky: CGFloat = 0.26

    var body: some View {
        GeometryReader { g in
            let side = g.size.width, top = g.size.height - side, lag = Depth.lag(reduceMotion)
            ZStack(alignment: .top) {
                GroundFall(painting: .house, moment: moment, from: top + side * Self.foot, lag: lag)
                AppsInTheWall(moment: moment, clear: clear, side: side)
                    .meltsAway(from: Self.foot)
                    .overlay(alignment: .top) { SkyAbove(moment: moment, melt: 40) }
                    .overlay(alignment: .top) {
                        let disc = side * 0.32
                        LockRing(progress: progress, clear: clear, size: disc)
                            .padding(.top, side * AppsInTheWall.heart - disc / 2)
                    }
                    .animation(.easeInOut(duration: 1.5), value: moment)
                    .farAway(lag: lag)
                    .padding(.top, top)
                GivesWay(painting: .house, moment: moment, from: top + side * Self.foot, lag: lag)
            }
            .animation(reduceMotion ? nil : .smooth(duration: 0.9), value: clear)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The wall and its windows, as wide and as tall as `side`: twice, open inside a circle that grows from the lock and behind
/// the glass outside it, so nothing fades through anything.
struct AppsInTheWall: View {
    let moment: SkyMoment
    let clear: Bool
    let side: CGFloat

    /// How far down the middle of the windows is.
    static let heart: CGFloat = 0.6135

    var body: some View {
        ZStack {
            wall(open: true).clipShape(Opening(hole: clear ? 1 : 0, heart: side * Self.heart, outside: false))
            wall(open: false).clipShape(Opening(hole: clear ? 1 : 0, heart: side * Self.heart, outside: true), style: FillStyle(eoFill: true))
        }
        .frame(width: side, height: side)
        // The painting's left is left, in an Arabic layout too.
        .environment(\.layoutDirection, .leftToRight)
    }

    /// The two neighbouring hours, blended, as in `SkyPainting`.
    private func wall(open: Bool) -> some View {
        ZStack {
            painting(moment.from, open)
            if moment.mix > 0.02 { painting(moment.to, open).opacity(moment.mix) }
        }
        .compositingGroup()
    }

    private func painting(_ frame: SkyFrame, _ open: Bool) -> some View {
        Image("scene-apps-\(frame.rawValue)" + (open ? "-open" : "")).resizable().frame(width: side, height: side)
    }

    /// A circle round the lock, which grows past the corners, or everything but that.
    private struct Opening: Shape {
        /// 0 to 1.
        var hole: CGFloat
        let heart: CGFloat, outside: Bool
        var animatableData: CGFloat {
            get { hole }
            set { hole = newValue }
        }

        func path(in rect: CGRect) -> Path {
            var path = outside ? Path(rect.insetBy(dx: -20, dy: -20)) : Path()
            let reach = hypot(rect.width / 2, max(heart, rect.height - heart)) * 1.1 * hole
            path.addEllipse(in: CGRect(x: rect.midX - reach, y: heart - reach, width: reach * 2, height: reach * 2))
            return path
        }
    }
}

/// The lock on its disc, in a ring that fills with what is being waited for.
struct LockRing: View {
    let progress: Double?
    let clear: Bool
    let size: CGFloat
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark, line = size * 0.055
        ZStack {
            Circle().fill(Palette.card)
                .shadow(color: .black.opacity(dark ? 0.55 : 0.26), radius: size * 0.13, y: size * 0.06)
            if let progress {
                Circle().stroke(Palette.ink.opacity(0.14), lineWidth: line).padding(line * 1.5)
                Circle().trim(from: 0, to: min(1, max(0.001, progress)))
                    // Palm is done: a short unlock clears the glass over a reading still under way.
                    // Saffron, as the bars of the day's reading are; the pages left are said in words over the sky.
                    .stroke(progress >= 1 ? Palette.palmDeep : Palette.saffron, style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(line * 1.5)
            }
            Image(systemName: clear ? "lock.open.fill" : "lock.fill")
                .font(.system(size: size * 0.36, weight: .bold)).foregroundStyle(Palette.ink)
                .contentTransition(.symbolEffect(.replace))
        }
        .frame(width: size, height: size)
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// A day of the lock in a few seconds, over and over, for whoever hasn't got it: read on, the reading done, the apps open;
/// and the next day.
@MainActor
enum LockDay {
    static let begun = 12.0 / 21
    /// A picture of it open: "lock-free-open".
    static var startsOpen: Bool { ScreenshotMode.screen?.contains("-open") == true }

    static func play(read: Binding<Double>, clear: Binding<Bool>) async {
        guard !ScreenshotMode.still, !UIAccessibility.isReduceMotionEnabled, await wait(1.4) else { return }
        while !Task.isCancelled {
            withAnimation(.easeInOut(duration: 1.6)) { read.wrappedValue = 1 }
            guard await wait(1.7) else { return }
            withAnimation(.smooth(duration: 0.9)) { clear.wrappedValue = true }
            guard await wait(4) else { return }
            withAnimation(.smooth(duration: 0.7)) { clear.wrappedValue = false }
            guard await wait(0.5) else { return }
            withAnimation(.easeInOut(duration: 0.7)) { read.wrappedValue = begun }
            guard await wait(2.6) else { return }
        }
    }

    private static func wait(_ seconds: Double) async -> Bool {
        try? await Task.sleep(for: .seconds(seconds))
        return !Task.isCancelled
    }
}
#endif
