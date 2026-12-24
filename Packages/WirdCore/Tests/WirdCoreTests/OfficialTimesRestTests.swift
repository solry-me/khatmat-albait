import XCTest
@testable import WirdCore

/// More official tables, beside OfficialTimesTests: every number was read from the page named beside it, never
/// calculated. A dash is a time the table doesn't give, or one the app knowingly differs on.
final class OfficialTimesRestTests: XCTestCase {
    private struct City {
        let name: String, lat: Double, lon: Double, zone: String, country: String, utcMinutes: Int
        let days: [(date: String, ramadan: Bool, times: String)]   // Fajr, sunrise, Dhuhr, Asr, Maghrib, Isha
    }

    /// UAE. Dubai: IACAD's yearly table (Excel, Wayback Machine). Abu Dhabi: Sheikh Zayed Grand Mosque Centre, Ramadan 1446 (PDF)
    private static let uae: [City] = [
        City(name: "Dubai", lat: 25.2048, lon: 55.2708, zone: "Asia/Dubai", country: "AE", utcMinutes: 240, days: [
            ("2025-02-08", false, "05:39 06:55 12:36 15:46 18:12 19:27"),
            ("2025-02-22", false, "05:31 06:45 12:35 15:51 18:20 19:34"),
            ("2025-03-01", true, "05:25 06:38 12:34 15:53 18:24 19:38"),
            ("2025-03-15", true, "05:11 06:25 12:31 15:54 18:31 19:45"),
            ("2025-03-29", true, "04:56 06:10 12:26 15:53 18:37 19:52"),
        ]),
        City(name: "Abu Dhabi", lat: 24.4539, lon: 54.3773, zone: "Asia/Dubai", country: "AE", utcMinutes: 240, days: [
            ("2025-03-01", true, "05:28 06:41 12:37 15:56 18:28 19:41"),
            ("2025-03-08", true, "05:22 06:35 12:36 15:57 18:31 19:44"),
            ("2025-03-15", true, "05:15 06:28 12:34 15:57 18:34 19:47"),
            ("2025-03-22", true, "05:08 06:21 12:32 15:56 18:37 19:51"),
            ("2025-03-29", true, "05:00 06:14 12:30 15:55 18:40 19:54"),
        ]),
    ]

    /// Palestine. Dar al-Ifta, Ramadan 1447: darifta.ps/press/imsakiah2026/imsakiah1447.jpg (Wayback Machine), by the times of al-Aqsa Mosque
    private static let palestine: [City] = [
        City(name: "Jerusalem", lat: 31.7683, lon: 35.2137, zone: "Asia/Hebron", country: "PS", utcMinutes: 120, days: [
            ("2026-02-19", true, "04:56 06:15 11:53 15:03 17:34 18:49"),
            ("2026-02-26", true, "04:49 06:08 11:52 15:06 17:40 18:55"),
            ("2026-03-05", true, "04:40 05:58 11:50 15:10 17:46 19:01"),
            ("2026-03-12", true, "04:31 05:50 11:48 15:12 17:51 19:06"),
            ("2026-03-19", true, "04:22 05:41 11:46 15:14 17:56 19:11"),
        ]),
    ]

    /// Lebanon. Dar al-Fatwa: darelfatwa.gov.lb, the day's times on its home page (Wayback Machine)
    private static let lebanon: [City] = [
        City(name: "Beirut", lat: 33.8938, lon: 35.5018, zone: "Asia/Beirut", country: "LB", utcMinutes: 120, days: [
            ("2025-02-11", false, "04:57 06:25 11:52 14:54 17:22 18:41"),
            ("2025-02-17", false, "04:52 06:19 11:52 14:58 17:28 18:46"),
            ("2025-03-05", true, "04:34 06:01 11:49 15:06 17:42 18:59"),
            ("2025-03-18", true, "04:16 05:43 11:46 15:11 17:52 19:09"),
            ("2025-03-21", true, "04:12 05:39 11:45 15:12 17:54 19:12"),
        ]),
    ]

    /// Libya. General Authority of Awqaf: awqaf.gov.ly, the day's times on its home page (Wayback Machine)
    private static let libya: [City] = [
        City(name: "Tripoli", lat: 32.8872, lon: 13.1913, zone: "Africa/Tripoli", country: "LY", utcMinutes: 120, days: [
            ("2025-04-13", false, "05:12 06:39 13:11 16:44 19:39 21:02"),
            ("2026-01-24", false, "06:39 08:06 13:23 16:11 18:35 19:58"),
            ("2026-02-02", false, "06:35 08:02 13:24 16:17 18:43 20:05"),
            ("2026-02-18", true, "06:23 07:47 13:25 16:29 18:58 20:19"),
            ("2026-03-12", true, "05:57 07:21 13:20 16:39 19:16 20:35"),
            ("2026-04-18", false, "05:04 06:33 13:10 16:44 19:42 21:07"),
        ]),
    ]

    /// Tunisia. National Institute of Meteorology: meteo.tn, Ramadan 1447 (PDFs with only imsak and Maghrib), and single times from the site
    private static let tunisia: [City] = [
        City(name: "Tunis", lat: 36.8065, lon: 10.1815, zone: "Africa/Tunis", country: "TN", utcMinutes: 60, days: [
            ("2026-02-19", true, "- - - - 18:06 -"),
            ("2026-02-26", true, "- - - - 18:13 -"),
            ("2026-03-05", true, "- - - - 18:20 -"),
            ("2026-03-12", true, "- - - - 18:26 -"),
            ("2026-03-19", true, "- - - - 18:33 -"),
        ]),
        City(name: "Sfax", lat: 34.7406, lon: 10.7603, zone: "Africa/Tunis", country: "TN", utcMinutes: 60, days: [
            ("2026-02-19", true, "- - - - 18:06 -"),
            ("2026-02-26", true, "- - - - 18:13 -"),
            ("2026-03-05", true, "- - - - 18:19 -"),
            ("2026-03-12", true, "- - - - 18:25 -"),
            ("2026-03-19", true, "- - - - 18:30 -"),
        ]),
        City(name: "Tunis, from the site", lat: 36.8065, lon: 10.1815, zone: "Africa/Tunis", country: "TN", utcMinutes: 60, days: [
            ("2023-11-11", false, "- - - - 17:16 -"),
            ("2026-12-24", false, "- - 12:26 - - -"),
        ]),
    ]

    /// Kuwait. Al-Ojairi calendar, Ramadan 1447 (its PDF, hosted by a company)
    private static let kuwait: [City] = [
        City(name: "Kuwait City", lat: 29.3759, lon: 47.9774, zone: "Asia/Kuwait", country: "KW", utcMinutes: 180, days: [
            ("2026-02-19", true, "05:05 06:24 12:02 15:15 17:40 18:57"),
            ("2026-02-26", true, "04:58 06:17 12:01 15:18 17:45 19:02"),
            ("2026-03-05", true, "04:51 06:10 12:00 15:20 17:50 19:06"),
            ("2026-03-12", true, "04:43 06:02 11:58 15:22 17:54 19:11"),
            ("2026-03-19", true, "04:34 05:53 11:56 15:23 17:59 19:15"),
        ]),
    ]

    /// Indonesia. Ministry of Religious Affairs (SIHAT): bimasislam.kemenag.go.id/jadwalimsakiyah, 2027
    private static let indonesia: [City] = [
        City(name: "Jakarta", lat: -6.2088, lon: 106.8456, zone: "Asia/Jakarta", country: "ID", utcMinutes: 420, days: [
            ("2027-02-08", true, "04:39 05:53 12:10 15:27 18:20 19:31"),
            ("2027-02-15", true, "04:41 05:55 12:10 15:23 18:19 19:30"),
            ("2027-02-22", true, "04:42 05:55 12:10 15:18 18:17 19:27"),
            ("2027-03-01", true, "04:43 05:55 12:09 15:12 18:15 19:24"),
            ("2027-03-08", true, "04:43 05:55 12:07 15:09 18:12 19:21"),
        ]),
        City(name: "Surabaya", lat: -7.2575, lon: 112.7521, zone: "Asia/Jakarta", country: "ID", utcMinutes: 420, days: [
            ("2027-02-08", true, "04:13 05:29 11:47 15:02 17:58 19:09"),
            ("2027-02-15", true, "04:16 05:30 11:47 14:58 17:57 19:07"),
            ("2027-02-22", true, "04:17 05:31 11:46 14:53 17:55 19:05"),
            ("2027-03-01", true, "04:18 05:31 11:45 14:46 17:52 19:01"),
            ("2027-03-08", true, "04:19 05:31 11:44 14:48 17:49 18:58"),
        ]),
        City(name: "Makassar", lat: -5.1477, lon: 119.4327, zone: "Asia/Makassar", country: "ID", utcMinutes: 480, days: [
            ("2027-02-08", true, "04:50 06:04 12:20 15:37 18:29 19:40"),
            ("2027-02-15", true, "04:51 06:05 12:20 15:34 18:28 19:38"),
            ("2027-02-22", true, "04:53 06:06 12:19 15:29 18:26 19:36"),
            ("2027-03-01", true, "04:53 06:05 12:18 15:23 18:24 19:33"),
            ("2027-03-08", true, "04:53 06:05 12:17 15:17 18:21 19:30"),
        ]),
        City(name: "Banda Aceh", lat: 5.5483, lon: 95.3238, zone: "Asia/Jakarta", country: "ID", utcMinutes: 420, days: [
            ("2027-02-08", true, "05:38 06:52 12:56 16:17 18:54 20:04"),
            ("2027-02-15", true, "05:38 06:51 12:56 16:16 18:54 20:04"),
            ("2027-02-22", true, "05:37 06:50 12:56 16:14 18:55 20:04"),
            ("2027-03-01", true, "05:36 06:48 12:55 16:11 18:55 20:03"),
            ("2027-03-08", true, "05:34 06:45 12:53 16:07 18:54 20:03"),
        ]),
    ]

    /// Northern Europe. Diyanet: namazvakitleri.diyanet.gov.tr (14351, 15702, 11002, 13976, 11915), 2027. Sweden's Islamiska Förbundet has the same table
    private static let europe: [City] = [
        City(name: "Stockholm", lat: 59.3293, lon: 18.0686, zone: "Europe/Stockholm", country: "SE", utcMinutes: 60, days: [
            ("2027-02-08", true, "05:22 07:36 12:07 13:56 16:28 18:26"),
            ("2027-02-15", true, "05:07 07:18 12:07 14:09 16:46 18:41"),
            ("2027-02-22", true, "04:50 06:59 12:06 14:22 17:04 18:57"),
            ("2027-03-01", true, "04:31 06:40 12:05 14:34 17:21 19:14"),
            ("2027-03-08", true, "04:10 06:20 12:04 14:46 17:38 19:31"),
        ]),
        City(name: "Oslo", lat: 59.9139, lon: 10.7522, zone: "Europe/Oslo", country: "NO", utcMinutes: 60, days: [
            ("2027-02-08", true, "05:51 08:08 12:36 14:22 16:54 18:55"),
            ("2027-02-15", true, "05:36 07:49 12:36 14:36 17:13 19:10"),
            ("2027-02-22", true, "05:18 07:30 12:35 14:49 17:31 19:27"),
            ("2027-03-01", true, "04:58 07:10 12:34 15:02 17:49 19:44"),
            ("2027-03-08", true, "04:37 06:49 12:33 15:14 18:06 20:02"),
        ]),
        City(name: "Berlin", lat: 52.52, lon: 13.405, zone: "Europe/Berlin", country: "DE", utcMinutes: 60, days: [
            ("2027-02-08", true, "05:41 07:30 12:26 14:41 17:11 18:47"),
            ("2027-02-15", true, "05:29 07:17 12:26 14:51 17:24 18:59"),
            ("2027-02-22", true, "05:16 07:02 12:25 15:01 17:38 19:11"),
            ("2027-03-01", true, "05:01 06:47 12:24 15:11 17:51 19:24"),
            ("2027-03-08", true, "04:45 06:31 12:22 15:20 18:03 19:37"),
        ]),
        City(name: "Amsterdam", lat: 52.3676, lon: 4.9041, zone: "Europe/Amsterdam", country: "NL", utcMinutes: 60, days: [
            ("2027-02-08", true, "06:15 08:04 13:00 15:15 17:45 19:21"),
            ("2027-02-15", true, "06:03 07:50 13:00 15:25 17:59 19:33"),
            ("2027-02-22", true, "05:50 07:36 12:59 15:35 18:12 19:45"),
            ("2027-03-01", true, "05:35 07:21 12:58 15:45 18:25 19:58"),
            ("2027-03-08", true, "05:19 07:05 12:56 15:54 18:38 20:11"),
        ]),
        City(name: "Brussels", lat: 50.8503, lon: 4.3517, zone: "Europe/Brussels", country: "BE", utcMinutes: 60, days: [
            ("2027-02-08", true, "06:16 08:02 13:02 15:22 17:52 19:24"),
            ("2027-02-15", true, "06:05 07:49 13:02 15:32 18:04 19:35"),
            ("2027-02-22", true, "05:53 07:36 13:01 15:41 18:17 19:47"),
            ("2027-03-01", true, "05:39 07:21 13:00 15:50 18:29 19:58"),
            ("2027-03-08", true, "05:24 07:06 12:59 15:59 18:41 20:10"),
        ]),
    ]

    /// France. Grande Mosquée de Paris, February 2026. Its Fajr and Isha follow no one angle: the app stays on 18°, 10 minutes before its Fajr
    private static let france: [City] = [
        City(name: "Paris", lat: 48.8566, lon: 2.3522, zone: "Europe/Paris", country: "FR", utcMinutes: 60, days: [
            ("2026-02-01", false, "- 08:21 13:09 15:25 17:51 -"),
            ("2026-02-08", false, "- 08:10 13:10 15:34 18:03 -"),
            ("2026-02-15", false, "- 07:59 13:10 15:43 18:14 -"),
            ("2026-02-22", true, "- 07:46 13:09 15:52 18:26 -"),
            ("2026-02-28", true, "- 07:35 13:08 15:59 18:35 -"),
        ]),
    ]

    /// Ireland. Islamic Cultural Centre of Ireland: islamireland.ie/api/prayer-times/2027.json (18°, 17°, twilight angle). It calls Isha by 19:30
    private static let ireland: [City] = [
        City(name: "Dublin", lat: 53.3498, lon: -6.2603, zone: "Europe/Dublin", country: "IE", utcMinutes: 0, days: [
            ("2027-02-08", true, "05:59 07:57 12:40 14:55 17:22 19:14"),
            ("2027-02-15", true, "05:47 07:44 12:40 15:05 17:35 19:26"),
            ("2027-02-22", true, "05:33 07:29 12:39 15:16 17:49 -"),
            ("2027-03-01", true, "05:18 07:13 12:38 15:25 18:02 -"),
            ("2027-03-08", true, "05:01 06:57 12:37 15:35 18:16 -"),
        ]),
    ]

    /// New Zealand. FIANZ, Ramadan 1447: fianz.com/ramzan-calendar
    private static let newZealand: [City] = [
        City(name: "Auckland", lat: -36.8485, lon: 174.7633, zone: "Pacific/Auckland", country: "NZ", utcMinutes: 780, days: [
            ("2026-02-19", true, "05:22 06:56 13:35 17:17 20:19 21:46"),
            ("2026-02-26", true, "05:32 07:03 13:34 17:13 20:10 21:35"),
            ("2026-03-01", true, "05:35 07:06 13:34 17:11 20:06 21:31"),
            ("2026-03-08", true, "05:44 07:12 13:32 17:06 19:56 21:19"),
            ("2026-03-15", true, "05:51 07:19 13:30 17:00 19:46 21:08"),
        ]),
    ]

    /// Australia. Ramadan 2027 timetable "verified by the Australian National Imams Council": islamicrelief.org.au
    private static let australia: [City] = [
        City(name: "Sydney", lat: -33.8688, lon: 151.2093, zone: "Australia/Sydney", country: "AU", utcMinutes: 660, days: [
            ("2027-02-08", true, "04:51 06:22 13:11 16:52 19:57 21:23"),
            ("2027-02-15", true, "05:00 06:28 13:11 16:51 19:51 21:14"),
            ("2027-02-22", true, "05:08 06:35 13:10 16:48 19:43 21:05"),
            ("2027-03-01", true, "05:16 06:41 13:09 16:45 19:35 20:55"),
            ("2027-03-08", true, "05:24 06:47 13:08 16:41 19:26 20:45"),
        ]),
        City(name: "Melbourne", lat: -37.8136, lon: 144.9631, zone: "Australia/Melbourne", country: "AU", utcMinutes: 660, days: [
            ("2027-02-08", true, "05:02 06:40 13:36 17:23 20:29 22:01"),
            ("2027-02-15", true, "05:13 06:47 13:36 17:20 20:22 21:51"),
            ("2027-02-22", true, "05:23 06:55 13:35 17:17 20:13 21:40"),
            ("2027-03-01", true, "05:32 07:02 13:34 17:12 20:04 21:28"),
            ("2027-03-08", true, "05:41 07:09 13:33 17:07 19:54 21:17"),
        ]),
    ]

    /// Iran. Tehran, Ramadan 1447, as printed by the ISNA news agency (the Institute of Geophysics' times)
    private static let iran: [City] = [
        City(name: "Tehran", lat: 35.6892, lon: 51.3890, zone: "Asia/Tehran", country: "IR", utcMinutes: 210, days: [
            ("2026-02-19", true, "05:23 06:47 12:18 - 18:08 -"),
            ("2026-02-26", true, "05:15 06:38 12:17 - 18:15 -"),
            ("2026-03-05", true, "05:06 06:29 12:16 - 18:21 -"),
            ("2026-03-12", true, "04:56 06:20 12:14 - 18:27 -"),
            ("2026-03-20", false, "04:45 06:08 12:12 - 18:34 -"),
        ]),
    ]

    /// United States. Islamic Association of Greater Detroit: iagd.net (Wayback Machine). It prints the later Asr, left out here
    private static let detroit: [City] = [
        City(name: "Rochester Hills", lat: 42.6400, lon: -83.1900, zone: "America/Detroit", country: "US", utcMinutes: -300, days: [
            ("2024-03-08", false, "05:38 - 12:44 - 18:32 19:49"),
            ("2026-02-14", false, "06:12 - 12:47 - 18:04 19:22"),
            ("2026-03-07", true, "05:40 - 12:44 - 18:30 19:48"),
            ("2026-12-24", false, "06:36 - 12:33 - 17:04 18:29"),
        ]),
        City(name: "Rochester Hills, summer clock", lat: 42.6400, lon: -83.1900, zone: "America/Detroit", country: "US", utcMinutes: -240, days: [
            ("2025-03-19", true, "06:20 - 13:41 - 19:43 21:02"),
        ]),
    ]

    /// London. East London Mosque and London Central Mosque, the same 2027 table
    private static let london: [City] = [
        City(name: "London", lat: 51.5074, lon: -0.1278, zone: "Europe/London", country: "GB", utcMinutes: 0, days: [
            ("2027-02-08", true, "05:47 07:24 12:20 14:37 17:05 18:37"),
            ("2027-02-15", true, "05:35 07:12 12:20 14:47 17:18 18:48"),
            ("2027-02-22", true, "05:21 06:58 12:19 14:56 17:30 18:58"),
            ("2027-03-01", true, "05:06 06:43 12:18 15:05 17:43 19:09"),
            ("2027-03-08", true, "04:50 06:27 12:16 15:14 17:55 19:18"),
        ]),
    ]

    private func check(_ cities: [City], within minutes: Int = 1, file: StaticString = #filePath, line: UInt = #line) throws {
        var utc = Calendar(identifier: .gregorian); utc.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        for city in cities {
            let place = PrayerLocation(latitude: city.lat, longitude: city.lon, timeZoneID: city.zone, countryCode: city.country, cityName: city.name)
            for row in city.days {
                let day = try XCTUnwrap(DayKey(string: row.date))
                let t = try XCTUnwrap(PrayerCalculator.times(on: day, at: place, method: place.automaticMethod, inRamadan: row.ramadan))
                let official = row.times.split(separator: " ")
                XCTAssertEqual(official.count, 6)
                for (i, (name, ours)) in [("Fajr", t.fajr), ("sunrise", t.sunrise), ("Dhuhr", t.dhuhr), ("Asr", t.asr), ("Maghrib", t.maghrib), ("Isha", t.isha)].enumerated() where official[i] != "-" {
                    let clock = official[i].split(separator: ":").compactMap { Int($0) }
                    let theirs = try XCTUnwrap(utc.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: clock[0], minute: clock[1])))
                        .addingTimeInterval(TimeInterval(-city.utcMinutes * 60))
                    let off = Int((ours.timeIntervalSince(theirs) / 60).rounded())
                    XCTAssertLessThanOrEqual(abs(off), minutes, "\(city.name) \(row.date) \(name): \(off) min from the official time", file: file, line: line)
                }
            }
        }
    }

    func testUAEMatchesDubaiAndAbuDhabi() throws { try check(Self.uae) }
    func testPalestineMatchesDarAlIfta() throws { try check(Self.palestine) }
    func testLebanonMatchesDarAlFatwa() throws { try check(Self.lebanon) }
    func testLibyaMatchesTheAwqafAuthority() throws { try check(Self.libya) }
    func testTunisiaMatchesTheMeteorologyInstitute() throws { try check(Self.tunisia) }
    func testKuwaitMatchesAlOjairi() throws { try check(Self.kuwait) }
    func testIndonesiaMatchesTheMinistry() throws { try check(Self.indonesia) }
    func testNorthernEuropeMatchesDiyanet() throws { try check(Self.europe) }
    func testParisMatchesTheGrandeMosquee() throws { try check(Self.france) }
    func testDublinMatchesTheIslamicCulturalCentre() throws { try check(Self.ireland) }
    func testNewZealandMatchesFIANZ() throws { try check(Self.newZealand) }
    func testAustraliaMatchesTheImamsCouncil() throws { try check(Self.australia) }
    func testTehranMatchesTheGeophysicsInstitute() throws { try check(Self.iran) }
    func testDetroitMatchesItsIslamicAssociation() throws { try check(Self.detroit) }
    /// The London table follows no one angle, so two minutes.
    func testLondonMatchesItsTwoCentralMosques() throws { try check(Self.london, within: 2) }
}
