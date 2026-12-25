import XCTest
@testable import WirdCore

final class MailLinkTests: XCTestCase {
    /// What a mail app makes of it.
    private func read(_ url: URL) -> (subject: String?, body: String?) {
        let query = url.absoluteString.split(separator: "?", maxSplits: 1).last.map(String.init) ?? ""
        let pairs = query.split(separator: "&").map { $0.split(separator: "=", maxSplits: 1).map(String.init) }
        func value(_ name: String) -> String? { pairs.first { $0.first == name }?.last?.removingPercentEncoding }
        return (value("subject"), value("body"))
    }

    func testAnEmailBegun() {
        let url = MailLink.url(to: "someone@example.com", subject: "سؤال من البيت", body: ["", "———", "الإصدار: 1.0"])
        XCTAssertTrue(url.absoluteString.hasPrefix("mailto:someone@example.com?subject=%D8"), url.absoluteString)
        XCTAssertEqual(read(url).subject, "سؤال من البيت")
        XCTAssertEqual(read(url).body, "\r\n———\r\nالإصدار: 1.0")
    }

    /// A house's people name it as they like: nothing in a name may cut the email short or start another field.
    func testNamesWithSignsInThem() {
        let name = "أبو خالد & عياله + ١٠٠٪ = 100% #1? «بيتنا» 🤍"
        let url = MailLink.url(to: "someone@example.com", subject: "بلاغ", body: [name, "بعده"])
        XCTAssertEqual(read(url).body, "\(name)\r\nبعده")
        XCTAssertFalse(url.absoluteString.contains("+"))
        XCTAssertEqual(url.absoluteString.filter { $0 == "&" }.count, 1)
        XCTAssertEqual(url.absoluteString.filter { $0 == "#" }.count, 0)
    }
}
