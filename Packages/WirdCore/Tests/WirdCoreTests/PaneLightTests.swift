import XCTest
@testable import WirdCore

final class PaneLightTests: XCTestCase {
    /// Every dark hour, and halfway from one to the next, on Home and in the majlis.
    func testTheSmallTextReadsAndTheCardIsTheLightPart() {
        for painting in [GroundTone.Painting.house, .majlis] {
            for moment in dark {
                let shade = PaneLight.shade(painting, at: moment), light = PaneLight.tone(over: painting, at: moment)
                XCTAssertLessThan(shade, 0.6, "\(painting) \(moment.from) \(moment.to)")
                for spot in PaneLight.spots(painting, at: moment) {
                    let card = PaneLight.card(over: spot, shade: shade, light: light)
                    XCTAssertGreaterThanOrEqual(PaneLight.reads(on: card), 4.5, "\(painting) \(moment.from) \(moment.to)")
                    let round = spot.faded(to: Tone(hex: 0x0B0A0A), shade)
                    XCTAssertGreaterThan((card.luminance + 0.05) / (round.luminance + 0.05), 1.12, "lighter than what is round it")
                }
            }
        }
    }

    /// The glow the owner likes is left alone where the words can stand on it.
    func testHomeNeedsNoShadeOnceItIsNight() {
        XCTAssertEqual(PaneLight.shade(.house, at: .still(.maghrib)), 0)
        XCTAssertEqual(PaneLight.shade(.house, at: .still(.isha)), 0)
        XCTAssertEqual(PaneLight.shade(.house, at: .still(.asr)), 0)
        XCTAssertLessThan(PaneLight.shade(.house, at: .still(.fajr)), 0.25)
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
