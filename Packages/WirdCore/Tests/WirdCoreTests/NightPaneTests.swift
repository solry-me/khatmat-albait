import XCTest
@testable import WirdCore

final class NightPaneTests: XCTestCase {
    /// Every dark hour, and halfway from one to the next, on every painting: the small text reads, and the colour is there.
    func testTheSmallTextReadsAtEveryDarkHour() {
        for painting in GroundTone.Painting.allCases {
            for moment in dark {
                let pane = NightPane.over(painting, at: moment), pools = GroundLight.pools(painting, at: moment)
                let strength = painting == .majlis ? 0.6 : 0.8
                for tone in GroundTone.ground(painting, at: moment) {
                    for (behind, light) in [(tone, pane.left), (tone, pane.right), (tone.faded(to: pools.left, strength), pane.left),
                                            (tone.faded(to: pools.right, strength), pane.right)] {
                        XCTAssertGreaterThanOrEqual(NightPane.reads(behind, pane.smoke, pane.share, light), 4.5,
                                                    "\(painting) \(moment.from) \(moment.to) \(moment.mix)")
                    }
                }
            }
        }
    }

    /// No darker than it has to be: at the hours Home is dark, a pane keeps most of what is behind it.
    func testThePaneIsClear() {
        for frame in [SkyFrame.fajr, .maghrib, .isha] {
            let share = NightPane.over(.house, at: .still(frame)).share
            XCTAssertLessThan(share, 0.45, "\(frame)")
        }
    }

    /// On the black page a pane still stands out from it, and has the hour's colour: not grey.
    func testItIsGlassWhereTheGroundIsBlack() {
        let page = Tone(hex: 0x0B0A0A)
        for moment in dark {
            let pane = NightPane.over(.house, at: moment)
            let side = NightPane.seen(page, pane.smoke, pane.share, pane.right)
            XCTAssertGreaterThan((side.luminance + 0.05) / (page.luminance + 0.05), 1.15)
            XCTAssertGreaterThan(max(side.red, side.green, side.blue) - min(side.red, side.green, side.blue), 0.02)
        }
    }

    private var dark: [SkyMoment] {
        let frames: [SkyFrame] = [.fajr, .glow, .maghrib, .isha]
        return frames.map(SkyMoment.still) + [(SkyFrame.glow, SkyFrame.maghrib), (.maghrib, .isha), (.isha, .fajr)].map { from, to in
            var moment = SkyMoment.still(from)
            moment.to = to
            moment.mix = 0.5
            return moment
        }
    }
}
