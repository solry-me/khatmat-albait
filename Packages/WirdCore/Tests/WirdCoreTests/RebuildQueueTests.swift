import XCTest
@testable import WirdCore

final class RebuildQueueTests: XCTestCase {
    @MainActor private final class Log { var lines: [String] = [] }

    /// «تسجيل الصلاة» just after Fajr: the day turning asks for a rebuild, then the tick asks for its own
    /// and waits. iOS may close the app as soon as the button's work returns, so the queue must be whole.
    @MainActor func testTheButtonWaitsForTheRebuildThatReplacedItsOwn() async {
        let queue = RebuildQueue(), log = Log()
        func rebuild(_ name: String) async {
            await queue.run {
                log.lines.append("\(name) emptied")
                for _ in 0..<20 { await Task.yield() }
                try? await Task.sleep(for: .milliseconds(5))
                log.lines.append("\(name) filled")
            }
        }
        Task { await rebuild("day") }
        await rebuild("tick")
        log.lines.append("returned")
        XCTAssertEqual(log.lines, ["day emptied", "day filled", "returned"], "one rebuild, done before the return")
    }

    @MainActor func testRebuildsNeverOverlapAndTheLastOneAskedForRuns() async {
        let queue = RebuildQueue(), log = Log()
        func rebuild(_ n: Int) async {
            await queue.run {
                log.lines.append("start \(n)")
                try? await Task.sleep(for: .milliseconds(3))
                log.lines.append("end \(n)")
            }
        }
        let turns = (1...6).map { n in Task { await rebuild(n) } }
        for turn in turns { await turn.value }
        XCTAssertEqual(log.lines.last, "end 6")
        for i in stride(from: 0, to: log.lines.count, by: 2) {
            XCTAssertEqual(log.lines[i].replacingOccurrences(of: "start", with: "end"), log.lines[i + 1])
        }
        log.lines = []
        await rebuild(7)
        XCTAssertEqual(log.lines, ["start 7", "end 7"])
    }
}
