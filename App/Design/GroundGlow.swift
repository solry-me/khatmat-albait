import CoreMotion
import SwiftUI
import WirdCore

/// What moves the light on the ground: the phone's tilt, and a swell when something is done. One for
/// the app (Apple asks for a single motion manager). It costs nothing at rest: the drawing stops when
/// the phone is still, and the sensor drops to a few readings a second until it moves again. Off with
/// Reduce Motion and in Low Power Mode. Tilt needs no permission and never leaves this object.
@MainActor
@Observable
final class GroundGlow {
    static let shared = GroundGlow()

    struct Light { var x = 0.0, y = 0.0, swell = 0.0 }

    /// Something is moving: the ground redraws thirty times a second. Observed.
    private(set) var awake = false

    @ObservationIgnored private let motion = CMMotionManager()
    @ObservationIgnored private var filter = TiltFilter()
    @ObservationIgnored private var lastReading: TimeInterval?
    @ObservationIgnored private var swellStart: Date?
    @ObservationIgnored private var screens = 0
    @ObservationIgnored private var sleepTask: Task<Void, Never>?

    /// A painted screen came up; motion runs while there is one.
    func appear() { screens += 1; start() }
    func disappear() {
        screens = max(0, screens - 1)
        if screens == 0 { stop() }
    }

    private var allowed: Bool {
        !ScreenshotMode.still && !UIAccessibility.isReduceMotionEnabled && !ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    func start() {
        guard screens > 0, allowed, motion.isDeviceMotionAvailable, !motion.isDeviceMotionActive else { return }
        motion.deviceMotionUpdateInterval = 1 / 5
        motion.startDeviceMotionUpdates(to: .main) { [weak self] reading, _ in
            guard let reading else { return }
            MainActor.assumeIsolated { self?.read(reading) }
        }
    }

    func stop() {
        motion.stopDeviceMotionUpdates()
        lastReading = nil
        filter = TiltFilter()
        if swellStart == nil { awake = false }
    }

    private func read(_ reading: CMDeviceMotion) {
        let dt = lastReading.map { reading.timestamp - $0 } ?? 0
        lastReading = reading.timestamp
        filter.feed(gravityX: reading.gravity.x, gravityY: reading.gravity.y, dt: dt)
        let moving = !filter.isAtRest
        if moving != awake, moving || swellStart == nil {
            awake = moving
            motion.deviceMotionUpdateInterval = moving ? 1 / 30 : 1 / 5
        }
    }

    /// The light swells: a prayer ticked, a page read, a part of the family's khatmah done.
    func swell() {
        guard !ScreenshotMode.still, !UIAccessibility.isReduceMotionEnabled else { return }
        swellStart = .now
        awake = true
        sleepTask?.cancel()
        sleepTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(GroundLight.swellLength + 0.1))
            guard !Task.isCancelled, let self else { return }
            swellStart = nil
            awake = !filter.isAtRest
        }
    }

    func light(at date: Date) -> Light {
        // "home-tilt", "circle-t2130-swell": the light held still for a screenshot.
        if let screen = ScreenshotMode.screen {
            return Light(x: screen.hasSuffix("-tilt") ? -0.9 : 0, y: screen.hasSuffix("-tilt") ? 0.5 : 0,
                         swell: screen.hasSuffix("-swell") ? 1 : 0)
        }
        return Light(x: filter.x, y: filter.y, swell: swellStart.map { GroundLight.swell(after: date.timeIntervalSince($0)) } ?? 0)
    }
}

/// The hour's light on the ground: two soft pools of the painting's own colours over its fall to the
/// page (`GroundFall`), sliding with the phone, lagging a little behind a scroll, and swelling warm
/// when something is done. They fade out before the painting and before the page, so both joins stay
/// exact.
struct GroundPools: View {
    let painting: GroundTone.Painting
    let moment: SkyMoment
    /// How far the page has been scrolled.
    var scrolled: CGFloat = 0
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let glow = GroundGlow.shared
        let pools = GroundLight.pools(painting, at: moment), places = GroundLight.places(painting), dark = moment.dominant.isDark
        let strength = painting == .majlis ? 0.6 : dark ? 0.8 : 0.76
        GeometryReader { g in
            TimelineView(.animation(minimumInterval: 1 / 30, paused: !glow.awake || scenePhase != .active)) { time in
                let light = glow.light(at: time.date)
                let w = g.size.width, h = g.size.height
                let lag = min(scrolled * 0.12, 46)
                ZStack {
                    // The far pool moves more than the near one, so the light has depth.
                    pool(pools.left, width: w * places.left.width, opacity: strength)
                        .position(x: w * places.left.x + 150 * light.x, y: h * places.left.y + 80 * light.y + lag)
                    pool(pools.right, width: w * places.right.width, opacity: strength)
                        .position(x: w * places.right.x + 210 * light.x, y: h * places.right.y + 110 * light.y + lag)
                    if light.swell > 0 {
                        // Deep lamplight at night: a paler one took the small grey text under 4.5:1 at
                        // the top of the swell, at every dark hour.
                        pool(Tone(hex: dark ? 0xC97F2B : 0xFFD98A), width: w * (1.5 + 0.6 * light.swell), opacity: 0.8 * light.swell)
                            .position(x: w * 0.5 + 70 * light.x, y: h * 0.24)
                    }
                }
                .frame(width: w, height: h)
            }
        }
        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.17),
                                     .init(color: .black, location: 0.34), .init(color: .black.opacity(0.5), location: 0.62),
                                     .init(color: .clear, location: 1)],
                             startPoint: .top, endPoint: .bottom))
        // Painting coordinates: left is left, in an Arabic layout too.
        .environment(\.layoutDirection, .leftToRight)
        .onAppear { glow.appear() }
        .onDisappear { glow.disappear() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { glow.start() } else { glow.stop() } }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func pool(_ tone: Tone, width: CGFloat, opacity: Double) -> some View {
        let color = Color(tone)
        return EllipticalGradient(stops: [.init(color: color, location: 0), .init(color: color.opacity(0.84), location: 0.25),
                                          .init(color: color.opacity(0.5), location: 0.5), .init(color: color.opacity(0.16), location: 0.75),
                                          .init(color: color.opacity(0), location: 1)])
            .frame(width: width, height: width * 0.8)
            .opacity(opacity)
    }
}
