import XCTest
@testable import WirdCore

final class GroundToneTests: XCTestCase {
    private let cream = Tone(hex: 0xE5DCCD), night = Tone(hex: 0x0B0A0A)

    func testLabRoundTrip() {
        for hex in [0xF7A852, 0x46261D, 0x0B0A0A, 0xFFFFFF, 0x000000, 0x4E4E55] as [UInt32] {
            let tone = Tone(hex: hex), back = Tone(lab: tone.lab)
            XCTAssertEqual(tone.red, back.red, accuracy: 0.002)
            XCTAssertEqual(tone.green, back.green, accuracy: 0.002)
            XCTAssertEqual(tone.blue, back.blue, accuracy: 0.002)
        }
    }

    func testTheFallStartsOnThePaintingAndEndsOnThePage() {
        for painting in GroundTone.Painting.allCases {
            for frame in SkyFrame.allCases {
                let page = frame.isDark ? night : cream
                XCTAssertEqual(GroundTone.ground(painting, frame).count, 7)
                for ground in GroundTone.ground(painting, frame) {
                    let stops = GroundTone.fall(from: ground, to: page, dark: frame.isDark)
                    XCTAssertEqual(stops.first?.tone, ground)
                    XCTAssertEqual(stops.last?.tone, page)
                    XCTAssertEqual(stops.map(\.location), stops.map(\.location).sorted())
                    // One way only: it darkens all the way to the night, or lightens all the way to paper.
                    let light = stops.map { $0.tone.lab.l }
                    XCTAssertEqual(light, frame.isDark ? light.sorted(by: >) : light.sorted(), "\(painting) \(frame)")
                    // No visible step between neighbours.
                    for (a, b) in zip(light, light.dropFirst()) { XCTAssertLessThan(abs(a - b), 0.09, "\(painting) \(frame)") }
                }
            }
        }
    }

    func testTheGroundFollowsThePaintingsCrossFade() {
        let asr = SkyMoment.still(.asr)
        XCTAssertEqual(GroundTone.ground(.house, at: asr), GroundTone.ground(.house, .asr))
        var half = asr
        half.to = .glow; half.mix = 0.5
        let a = GroundTone.ground(.house, .asr), b = GroundTone.ground(.house, .glow)
        for (now, ends) in zip(GroundTone.ground(.house, at: half), zip(a, b)) {
            XCTAssertEqual(now.green, (ends.0.green + ends.1.green) / 2, accuracy: 0.0001)
        }
    }
}
