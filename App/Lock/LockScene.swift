#if LOCK      // App/Lock/AppLock.swift
import SwiftUI

/// What the lock does, seen before a word is read: apps in all their colours behind frosted glass, and over them the lock
/// in a ring that fills with the day's reading. Once it is done the glass clears from the lock outwards, and they stand
/// there sharp. Drawn as kinds of app, never as anyone's own icon.
struct LockScene: View {
    /// How far the ring is, 0 to 1; nil where nothing is being waited for.
    let progress: Double?
    let clear: Bool
    /// Its height, the clock's strip included. The words stand at its foot, where the apps have melted into the page.
    let height: CGFloat
    /// A picture in a frame of its own (setup) and not the top of a page: nothing melts, and the lock is in its middle.
    var framed = false
    /// The clock's strip, where the apps melt into the page as they do at the foot: sharp, they stood right behind the time.
    var clock: CGFloat = 0
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// What the disc measures, and how far down its middle is.
    private var disc: CGFloat { min(148, height * 0.42) }
    private var heart: CGFloat { height * (framed ? 0.5 : 0.56) }

    var body: some View {
        let dark = scheme == .dark, page = framed ? Palette.card : dark ? Palette.night : Palette.plainPage
        ZStack(alignment: .top) {
            BehindGlass(clear: clear, heart: heart, tint: page.opacity(dark ? 0.46 : 0.4)) { AppWall(frosted: $0).equatable() }
                .frame(height: height, alignment: .top)
                .mask {
                    LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.7), .init(color: framed ? .black : .clear, location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
                .overlay(alignment: .top) {
                    LinearGradient(stops: [.init(color: page.opacity(0.94), location: 0), .init(color: page.opacity(0.86), location: 0.55), .init(color: page.opacity(0), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: clock * 1.5)
                }
            lock(dark: dark).padding(.top, heart - disc / 2)
        }
        .frame(maxWidth: .infinity)
        .frame(height: height, alignment: .top)
        .clipped()
        .animation(reduceMotion ? nil : .smooth(duration: 0.9), value: clear)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func lock(dark: Bool) -> some View {
        // Palm is done: a short unlock clears the glass over a reading still under way.
        let full = progress ?? 0 >= 1, line = disc * 0.05
        return ZStack {
            Circle().fill(dark ? Color(hex: 0x1E1A18) : Color(hex: 0xFFFCF5))
                .shadow(color: .black.opacity(dark ? 0.5 : 0.2), radius: 18, y: 8)
            if let progress {
                Circle().stroke(Palette.ink.opacity(0.14), lineWidth: line).padding(line * 1.6)
                Circle().trim(from: 0, to: min(1, max(0.001, progress)))
                    .stroke(full ? Palette.palm : Palette.saffron, style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(line * 1.6)
            }
            Image(systemName: clear ? "lock.open.fill" : "lock.fill")
                .font(.system(size: disc * 0.36, weight: .bold)).foregroundStyle(Palette.ink)
                .contentTransition(.symbolEffect(.replace))
        }
        .frame(width: disc, height: disc)
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// Apps behind frosted glass that clears in a circle from `heart`, its middle that far down: the same apps twice, sharp
/// inside the circle and frosted outside it, so nothing fades through anything. (The glass is drawn, by `AppTile`: iOS's
/// own thinnest material left smudges where the apps had been.)
struct BehindGlass<Apps: View>: View {
    let clear: Bool
    let heart: CGFloat
    let tint: Color
    @ViewBuilder let apps: (_ frosted: Bool) -> Apps

    var body: some View {
        ZStack {
            apps(false).clipShape(Opening(hole: clear ? 1 : 0, heart: heart, outside: false))
            apps(true).drawingGroup()
                .overlay { tint }
                .clipShape(Opening(hole: clear ? 1 : 0, heart: heart, outside: true), style: FillStyle(eoFill: true))
        }
    }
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

/// Five columns of apps, each a little lower or higher than the next, running out of the screen on every side.
private struct AppWall: View, Equatable {
    let frosted: Bool
    private static let columns = [[7, 1, 5, 9, 2, 8], [0, 4, 2, 8, 3, 6], [5, 3, 9, 0, 7, 1], [8, 6, 1, 4, 5, 2], [2, 0, 7, 3, 6, 9]]

    var body: some View {
        GeometryReader { g in
            // By the width of the phone, and no wider than on the largest: an iPad's window is drawn as a phone's.
            let side = min(g.size.width, 440) * 0.22, gap = side * 0.18
            HStack(alignment: .top, spacing: gap) {
                ForEach(Array(Self.columns.enumerated()), id: \.offset) { i, column in
                    VStack(spacing: gap) {
                        ForEach(Array(column.enumerated()), id: \.offset) { _, kind in AppTile(kind: kind, side: side, frosted: frosted) }
                    }
                    .padding(.top, i.isMultiple(of: 2) ? 0 : side * 0.55)
                }
            }
            .fixedSize()
            .frame(width: g.size.width, alignment: .top)
            .offset(y: -side * 0.72)
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// A kind of app in its colour: the lock's wall and Plus's row. The colours are the paintings' own, deeper: sweets' pinks
/// and greens belonged to another app.
struct AppTile: View {
    let kind: Int, side: CGFloat
    /// As through frosted glass: its shape and colour stay, its picture is out of focus and its colour glows round it.
    var frosted = false

    static let kinds: [(symbol: String, colour: UInt32)] = [
        ("play.fill", 0xC9472F), ("music.note", 0x1F7A6B), ("gamecontroller.fill", 0x5A4A9C), ("bubble.fill", 0x4E9163),
        ("camera.fill", 0xA8476F), ("cart.fill", 0xE39A2D), ("heart.fill", 0xD9694F), ("tv.fill", 0x33638F),
        ("globe", 0x3F8CA0), ("newspaper.fill", 0xB9772B),
    ]

    var body: some View {
        let app = Self.kinds[kind], shape = RoundedRectangle(cornerRadius: side * 0.27, style: .continuous)
        Image(systemName: app.symbol).font(.system(size: side * 0.42, weight: .bold)).foregroundStyle(.white)
            .blur(radius: frosted ? side * 0.08 : 0).opacity(frosted ? 0.8 : 1)
            .frame(width: side, height: side)
            .background {
                shape.fill(Color(hex: app.colour))
                    .overlay { shape.fill(LinearGradient(colors: [.white.opacity(0.2), .clear], startPoint: .top, endPoint: .center)) }
                    .shadow(color: frosted ? Color(hex: app.colour).opacity(0.55) : .black.opacity(0.16),
                            radius: frosted ? side * 0.16 : 6, y: frosted ? 0 : 4)
            }
    }
}
#endif
