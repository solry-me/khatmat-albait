import XCTest
@testable import WirdCore

/// The app against the official published tables, minute by minute. Every number was read from the official page named
/// beside it, never calculated. Clock times are compared through a fixed offset, so an old time zone database on the
/// test machine (Morocco left GMT+1 on 20 September 2026) can't change the result.
final class OfficialTimesTests: XCTestCase {
    private struct City {
        let name: String, lat: Double, lon: Double, zone: String, country: String, utcMinutes: Int
        let days: [(date: String, ramadan: Bool, times: String)]   // Fajr, sunrise, Dhuhr, Asr, Maghrib, Isha
    }

    /// Ministry of Religious Affairs: marw.gov.dz/media/calendrier/1448 (Alger, Djelfa, Adrar PDFs), Ramadan 1448
    private static let algeria: [City] = [
        City(name: "Algiers", lat: 36.7538, lon: 3.0588, zone: "Africa/Algiers", country: "DZ", utcMinutes: 60, days: [
            ("2027-02-08", true, "06:17 07:44 13:02 15:58 18:24 19:44"),
            ("2027-02-15", true, "06:10 07:37 13:02 16:04 18:31 19:50"),
            ("2027-02-22", true, "06:02 07:29 13:02 16:09 18:38 19:57"),
            ("2027-03-01", true, "05:54 07:19 13:01 16:13 18:45 20:03"),
            ("2027-03-08", true, "05:44 07:10 12:59 16:17 18:52 20:10"),
        ]),
        City(name: "Djelfa", lat: 34.6728, lon: 3.263, zone: "Africa/Algiers", country: "DZ", utcMinutes: 60, days: [
            ("2027-02-08", true, "06:15 07:40 13:02 16:01 18:26 19:44"),
            ("2027-02-15", true, "06:09 07:33 13:02 16:06 18:33 19:50"),
            ("2027-02-22", true, "06:02 07:26 13:01 16:10 18:40 19:56"),
            ("2027-03-01", true, "05:53 07:17 13:00 16:14 18:46 20:02"),
            ("2027-03-08", true, "05:44 07:08 12:58 16:18 18:52 20:08"),
        ]),
        City(name: "Adrar", lat: 27.8743, lon: -0.2939, zone: "Africa/Algiers", country: "DZ", utcMinutes: 60, days: [
            ("2027-02-08", true, "06:25 07:45 13:16 16:24 18:50 20:02"),
            ("2027-02-15", true, "06:20 07:39 13:16 16:28 18:56 20:07"),
            ("2027-02-22", true, "06:15 07:33 13:15 16:31 19:00 20:11"),
            ("2027-03-01", true, "06:09 07:26 13:14 16:33 19:05 20:15"),
            ("2027-03-08", true, "06:01 07:19 13:12 16:35 19:09 20:19"),
        ]),
    ]

    /// Ministry of Endowments and Religious Affairs: mara.gov.om/calendar_page2.asp (Wayback Machine)
    private static let oman: [City] = [
        City(name: "Muscat", lat: 23.588, lon: 58.3829, zone: "Asia/Muscat", country: "OM", utcMinutes: 240, days: [
            ("2025-03-01", true, "05:14 06:29 12:24 15:45 18:15 19:25"),
            ("2025-03-08", true, "05:08 06:23 12:23 15:46 18:18 19:28"),
            ("2025-03-15", true, "05:01 06:16 12:21 15:46 18:21 19:31"),
            ("2025-03-22", true, "04:54 06:09 12:19 15:45 18:24 19:34"),
            ("2025-03-29", true, "04:46 06:02 12:17 15:44 18:26 19:37"),
            ("2025-12-15", false, "05:21 06:41 12:07 15:08 17:28 18:43"),
        ]),
    ]

    /// Ministry of Islamic Affairs: islam.gov.bh/PrayerTimes (2018, Wayback Machine); Qatar Calendar House almanac (24 Dec 2026)
    private static let bahrain: [City] = [
        City(name: "Manama", lat: 26.2235, lon: 50.5876, zone: "Asia/Bahrain", country: "BH", utcMinutes: 180, days: [
            ("2018-02-06", false, "05:01 06:19 11:52 15:01 17:25 18:55"),
            ("2026-12-24", false, "05:00 06:22 11:37 14:33 16:53 18:23"),
        ]),
    ]

    /// Umm al-Qura calendar, KACST: ummulqura.org.sa, year 1448 (read 24 Dec 2026)
    private static let saudi: [City] = [
        City(name: "Riyadh", lat: 24.7136, lon: 46.6753, zone: "Asia/Riyadh", country: "SA", utcMinutes: 180, days: [
            ("2027-02-07", false, "05:13 06:32 12:08 15:19 17:43 19:13"),
            ("2027-02-08", true, "05:12 06:32 12:08 15:20 17:44 19:44"),
            ("2027-02-15", true, "05:09 06:27 12:08 15:23 17:48 19:48"),
            ("2027-02-22", true, "05:04 06:22 12:07 15:25 17:52 19:52"),
            ("2027-03-01", true, "04:58 06:16 12:06 15:27 17:56 19:56"),
            ("2027-03-08", true, "04:52 06:09 12:05 15:28 17:59 19:59"),
            ("2027-03-09", false, "04:51 06:08 12:04 15:28 18:00 19:30"),
        ]),
        City(name: "Jeddah", lat: 21.5433, lon: 39.1728, zone: "Asia/Riyadh", country: "SA", utcMinutes: 180, days: [
            ("2027-02-07", false, "05:41 06:58 12:38 15:53 18:17 19:47"),
            ("2027-02-08", true, "05:40 06:58 12:38 15:53 18:18 20:18"),
            ("2027-02-15", true, "05:37 06:54 12:38 15:55 18:21 20:21"),
            ("2027-02-22", true, "05:33 06:49 12:37 15:57 18:25 20:25"),
            ("2027-03-01", true, "05:28 06:44 12:36 15:58 18:28 20:28"),
            ("2027-03-08", true, "05:23 06:38 12:35 15:58 18:31 20:31"),
            ("2027-03-09", false, "05:22 06:37 12:34 15:58 18:31 20:01"),
        ]),
        City(name: "Makkah", lat: 21.4225, lon: 39.8262, zone: "Asia/Riyadh", country: "SA", utcMinutes: 180, days: [
            ("2027-02-07", false, "05:38 06:55 12:35 15:50 18:14 19:44"),
            ("2027-02-08", true, "05:38 06:55 12:35 15:50 18:15 20:15"),
            ("2027-02-15", true, "05:35 06:51 12:35 15:53 18:19 20:19"),
            ("2027-02-22", true, "05:30 06:46 12:35 15:54 18:22 20:22"),
            ("2027-03-01", true, "05:25 06:41 12:34 15:55 18:25 20:25"),
            ("2027-03-08", true, "05:20 06:35 12:32 15:55 18:28 20:28"),
            ("2027-03-09", false, "05:19 06:35 12:32 15:55 18:28 19:58"),
        ]),
        City(name: "Madinah", lat: 24.4686, lon: 39.6142, zone: "Asia/Riyadh", country: "SA", utcMinutes: 180, days: [
            ("2027-02-07", false, "05:41 07:00 12:36 15:48 18:11 19:41"),
            ("2027-02-08", true, "05:41 07:00 12:36 15:48 18:12 20:12"),
            ("2027-02-15", true, "05:37 06:55 12:36 15:51 18:16 20:16"),
            ("2027-02-22", true, "05:32 06:50 12:35 15:53 18:20 20:20"),
            ("2027-03-01", true, "05:26 06:44 12:34 15:55 18:24 20:24"),
            ("2027-03-08", true, "05:20 06:37 12:33 15:56 18:28 20:28"),
            ("2027-03-09", false, "05:19 06:36 12:33 15:56 18:28 19:58"),
        ]),
        City(name: "Dammam", lat: 26.4207, lon: 50.0888, zone: "Asia/Riyadh", country: "SA", utcMinutes: 180, days: [
            ("2027-02-07", false, "05:00 06:21 11:54 15:04 17:27 18:57"),
            ("2027-02-08", true, "05:00 06:20 11:54 15:04 17:28 19:28"),
            ("2027-02-15", true, "04:56 06:15 11:54 15:08 17:32 19:32"),
            ("2027-02-22", true, "04:51 06:10 11:54 15:10 17:37 19:37"),
            ("2027-03-01", true, "04:44 06:03 11:52 15:12 17:41 19:41"),
            ("2027-03-08", true, "04:38 05:56 11:51 15:14 17:45 19:45"),
            ("2027-03-09", false, "04:37 05:55 11:51 15:14 17:46 19:16"),
        ]),
        City(name: "Khobar", lat: 26.2172, lon: 50.1971, zone: "Asia/Riyadh", country: "SA", utcMinutes: 180, days: [
            ("2027-02-07", false, "05:00 06:20 11:54 15:04 17:27 18:57"),
            ("2027-02-08", true, "04:59 06:19 11:54 15:04 17:27 19:27"),
            ("2027-02-15", true, "04:55 06:15 11:54 15:08 17:32 19:32"),
            ("2027-02-22", true, "04:50 06:09 11:53 15:10 17:37 19:37"),
            ("2027-03-01", true, "04:44 06:03 11:52 15:12 17:41 19:41"),
            ("2027-03-08", true, "04:37 05:56 11:51 15:13 17:45 19:45"),
            ("2027-03-09", false, "04:36 05:55 11:50 15:13 17:45 19:15"),
        ]),
        City(name: "Taif", lat: 21.2703, lon: 40.4158, zone: "Asia/Riyadh", country: "SA", utcMinutes: 180, days: [
            ("2027-02-07", false, "05:36 06:53 12:33 15:48 18:12 19:42"),
            ("2027-02-08", true, "05:35 06:52 12:33 15:48 18:13 20:13"),
            ("2027-02-15", true, "05:32 06:49 12:33 15:50 18:17 20:17"),
            ("2027-02-22", true, "05:28 06:44 12:32 15:52 18:20 20:20"),
            ("2027-03-01", true, "05:23 06:39 12:31 15:53 18:23 20:23"),
            ("2027-03-08", true, "05:18 06:33 12:30 15:53 18:26 20:26"),
            ("2027-03-09", false, "05:17 06:32 12:30 15:53 18:26 19:56"),
        ]),
        City(name: "Buraydah", lat: 26.326, lon: 43.975, zone: "Asia/Riyadh", country: "SA", utcMinutes: 180, days: [
            ("2027-02-07", false, "05:25 06:45 12:19 15:29 17:52 19:22"),
            ("2027-02-08", true, "05:24 06:45 12:19 15:29 17:52 19:52"),
            ("2027-02-15", true, "05:20 06:40 12:19 15:32 17:57 19:57"),
            ("2027-02-22", true, "05:15 06:34 12:18 15:35 18:02 20:02"),
            ("2027-03-01", true, "05:09 06:28 12:17 15:37 18:06 20:06"),
            ("2027-03-08", true, "05:02 06:21 12:16 15:38 18:10 20:10"),
            ("2027-03-09", false, "05:01 06:20 12:15 15:38 18:10 19:40"),
        ]),
        City(name: "Tabuk", lat: 28.3838, lon: 36.555, zone: "Asia/Riyadh", country: "SA", utcMinutes: 180, days: [
            ("2027-02-07", false, "05:56 07:18 12:48 15:56 18:18 19:48"),
            ("2027-02-08", true, "05:55 07:17 12:48 15:56 18:19 20:19"),
            ("2027-02-15", true, "05:51 07:12 12:48 16:00 18:24 20:24"),
            ("2027-02-22", true, "05:45 07:05 12:48 16:03 18:29 20:29"),
            ("2027-03-01", true, "05:38 06:59 12:47 16:06 18:34 20:34"),
            ("2027-03-08", true, "05:31 06:51 12:45 16:07 18:38 20:38"),
            ("2027-03-09", false, "05:30 06:50 12:45 16:07 18:39 20:09"),
        ]),
        City(name: "Abha", lat: 18.2164, lon: 42.5053, zone: "Asia/Riyadh", country: "SA", utcMinutes: 180, days: [
            ("2027-02-07", false, "05:25 06:41 12:25 15:42 18:08 19:38"),
            ("2027-02-08", true, "05:25 06:40 12:25 15:42 18:08 20:08"),
            ("2027-02-15", true, "05:22 06:37 12:25 15:44 18:11 20:11"),
            ("2027-02-22", true, "05:19 06:33 12:24 15:44 18:14 20:14"),
            ("2027-03-01", true, "05:14 06:29 12:23 15:44 18:16 20:16"),
            ("2027-03-08", true, "05:10 06:23 12:21 15:44 18:18 20:18"),
            ("2027-03-09", false, "05:09 06:23 12:21 15:44 18:19 19:49"),
        ]),
        City(name: "Hail", lat: 27.5114, lon: 41.7208, zone: "Asia/Riyadh", country: "SA", utcMinutes: 180, days: [
            ("2027-02-07", false, "05:35 06:56 12:28 15:36 17:59 19:29"),
            ("2027-02-08", true, "05:34 06:55 12:28 15:37 18:00 20:00"),
            ("2027-02-15", true, "05:30 06:50 12:28 15:40 18:05 20:05"),
            ("2027-02-22", true, "05:24 06:44 12:27 15:43 18:10 20:10"),
            ("2027-03-01", true, "05:18 06:37 12:26 15:45 18:14 20:14"),
            ("2027-03-08", true, "05:11 06:30 12:25 15:47 18:18 20:18"),
            ("2027-03-09", false, "05:10 06:29 12:24 15:47 18:19 19:49"),
        ]),
        City(name: "Jazan", lat: 16.8892, lon: 42.5511, zone: "Asia/Riyadh", country: "SA", utcMinutes: 180, days: [
            ("2027-02-07", false, "05:24 06:39 12:24 15:42 18:09 19:39"),
            ("2027-02-08", true, "05:24 06:39 12:24 15:43 18:10 20:10"),
            ("2027-02-15", true, "05:21 06:36 12:24 15:44 18:12 20:12"),
            ("2027-02-22", true, "05:18 06:32 12:24 15:45 18:15 20:15"),
            ("2027-03-01", true, "05:14 06:28 12:23 15:44 18:17 20:17"),
            ("2027-03-08", true, "05:10 06:23 12:21 15:43 18:19 20:19"),
            ("2027-03-09", false, "05:09 06:22 12:21 15:43 18:19 19:49"),
        ]),
        City(name: "Najran", lat: 17.4924, lon: 44.1277, zone: "Asia/Riyadh", country: "SA", utcMinutes: 180, days: [
            ("2027-02-07", false, "05:18 06:33 12:18 15:35 18:02 19:32"),
            ("2027-02-08", true, "05:17 06:33 12:18 15:36 18:02 20:02"),
            ("2027-02-15", true, "05:15 06:30 12:18 15:37 18:05 20:05"),
            ("2027-02-22", true, "05:12 06:26 12:17 15:38 18:08 20:08"),
            ("2027-03-01", true, "05:08 06:21 12:16 15:38 18:10 20:10"),
            ("2027-03-08", true, "05:03 06:16 12:15 15:37 18:12 20:12"),
            ("2027-03-09", false, "05:02 06:16 12:14 15:37 18:12 19:42"),
        ]),
    ]

    /// Egyptian General Survey Authority: esa.gov.eg/monthlymwaket.aspx, Feb and Mar 2027
    private static let egypt: [City] = [
        City(name: "Cairo", lat: 30.0444, lon: 31.2357, zone: "Africa/Cairo", country: "EG", utcMinutes: 120, days: [
            ("2027-02-08", true, "05:13 06:41 12:09 15:15 17:38 18:56"),
            ("2027-02-15", true, "05:08 06:35 12:09 15:19 17:43 19:01"),
            ("2027-02-22", true, "05:02 06:29 12:08 15:22 17:49 19:06"),
            ("2027-03-01", true, "04:55 06:21 12:07 15:25 17:54 19:11"),
            ("2027-03-08", true, "04:47 06:13 12:06 15:27 17:58 19:16"),
        ]),
        City(name: "Alexandria", lat: 31.2001, lon: 29.9187, zone: "Africa/Cairo", country: "EG", utcMinutes: 120, days: [
            ("2027-02-08", true, "05:19 06:48 12:14 15:18 17:41 19:01"),
            ("2027-02-15", true, "05:13 06:42 12:14 15:23 17:47 19:06"),
            ("2027-02-22", true, "05:07 06:35 12:14 15:27 17:53 19:11"),
            ("2027-03-01", true, "05:00 06:27 12:13 15:30 17:58 19:16"),
            ("2027-03-08", true, "04:52 06:19 12:11 15:32 18:03 19:21"),
        ]),
    ]

    /// Diyanet: namazvakitleri.diyanet.gov.tr/en-US/9541, 2027
    private static let turkey: [City] = [
        City(name: "Istanbul", lat: 41.0082, lon: 28.9784, zone: "Europe/Istanbul", country: "TR", utcMinutes: 180, days: [
            ("2027-02-08", true, "06:35 08:01 13:23 16:09 18:36 19:57"),
            ("2027-02-15", true, "06:27 07:52 13:23 16:16 18:44 20:04"),
            ("2027-02-22", true, "06:18 07:43 13:23 16:22 18:53 20:12"),
            ("2027-03-01", true, "06:08 07:32 13:22 16:28 19:01 20:20"),
            ("2027-03-08", true, "05:57 07:21 13:20 16:33 19:09 20:28"),
        ]),
    ]

    /// Qatar Calendar House: qatarch.com, Ramadan 1447 timetable (PDF)
    private static let qatar: [City] = [
        City(name: "Doha", lat: 25.2854, lon: 51.531, zone: "Asia/Qatar", country: "QA", utcMinutes: 180, days: [
            ("2026-02-18", true, "04:49 06:07 11:49 15:05 17:32 19:02"),
            ("2026-02-25", true, "04:43 06:01 11:48 15:07 17:37 19:07"),
            ("2026-03-04", true, "04:37 05:54 11:47 15:08 17:40 19:10"),
            ("2026-03-11", true, "04:31 05:48 11:45 15:09 17:44 19:14"),
            ("2026-03-19", true, "04:22 05:39 11:43 15:09 17:47 19:17"),
        ]),
    ]

    /// General Iftaa Department: aliftaa.jo, daily page (2026 dates from the Wayback Machine)
    private static let jordan: [City] = [
        City(name: "Amman", lat: 31.9454, lon: 35.9284, zone: "Asia/Amman", country: "JO", utcMinutes: 180, days: [
            ("2026-02-01", false, "06:06 07:23 12:50 15:49 18:17 19:34"),
            ("2026-02-03", false, "06:05 07:22 12:50 15:51 18:19 19:36"),
            ("2026-02-14", false, "05:57 07:13 12:51 15:58 18:28 19:44"),
            ("2026-02-18", true, "05:53 07:09 12:51 16:01 18:32 19:47"),
            ("2026-03-01", true, "05:42 06:57 12:49 16:06 18:40 19:56"),
            ("2026-03-03", true, "05:40 06:55 12:49 16:07 18:42 19:57"),
            ("2026-03-09", true, "05:33 06:48 12:47 16:09 18:46 20:02"),
            ("2026-03-14", true, "05:26 06:42 12:46 16:10 18:50 20:05"),
            ("2026-12-24", false, "06:06 07:27 12:36 15:20 17:45 19:06"),
        ]),
    ]

    /// Ministry of Habous: habous.gov.ma, monthly data (Oct-Dec 2026) and daily page (Wayback Machine)
    private static let morocco: [City] = [
        City(name: "Rabat", lat: 34.0209, lon: -6.8416, zone: "Africa/Casablanca", country: "MA", utcMinutes: 0, days: [
            ("2025-03-01", false, "05:28 06:53 12:45 15:55 18:28 19:42"),
            ("2025-03-06", true, "05:21 06:47 12:44 15:58 18:32 19:46"),
            ("2025-03-26", true, "04:53 06:20 12:38 16:04 18:48 20:03"),
            ("2026-02-15", false, "05:43 07:09 12:46 15:47 18:15 19:30"),
            ("2026-02-17", false, "05:41 07:07 12:46 15:48 18:17 19:32"),
            ("2026-03-12", true, "05:14 06:39 12:42 16:00 18:37 19:51"),
        ]),
        City(name: "Rabat on GMT+1", lat: 34.0209, lon: -6.8416, zone: "Africa/Casablanca", country: "MA", utcMinutes: 60, days: [
            ("2026-03-24", false, "05:57 07:23 13:39 17:03 19:46 21:01"),
        ]),
        City(name: "Casablanca", lat: 33.5731, lon: -7.5898, zone: "Africa/Casablanca", country: "MA", utcMinutes: 0, days: [
            ("2026-10-05", false, "05:00 06:24 12:24 15:39 18:14 19:27"),
            ("2026-10-20", false, "05:11 06:36 12:20 15:25 17:56 19:09"),
            ("2026-11-05", false, "05:23 06:49 12:19 15:13 17:40 18:55"),
            ("2026-11-20", false, "05:35 07:03 12:21 15:06 17:30 18:47"),
            ("2026-12-10", false, "05:50 07:20 12:28 15:05 17:27 18:47"),
        ]),
    ]

    /// JAKIM, e-solat.gov.my, zone WLY01, the year 2026 (all 365 days compared on 24 Dec 2026)
    private static let malaysia: [City] = [
        City(name: "Kuala Lumpur", lat: 3.139, lon: 101.6869, zone: "Asia/Kuala_Lumpur", country: "MY", utcMinutes: 480, days: [
            ("2026-02-18", true, "06:18 07:26 13:30 16:48 19:29 20:39"),
            ("2026-02-25", true, "06:17 07:24 13:29 16:45 19:29 20:39"),
            ("2026-03-04", true, "06:16 07:22 13:28 16:42 19:28 20:38"),
            ("2026-03-11", true, "06:14 07:20 13:26 16:37 19:27 20:36"),
            ("2026-03-18", true, "06:11 07:17 13:24 16:31 19:26 20:35"),
            ("2026-07-15", false, "05:58 07:10 13:22 16:46 19:30 20:45"),
            ("2026-11-15", false, "05:49 06:58 13:01 16:22 18:59 20:11"),
        ]),
    ]

    /// Everyone's default for the country, within a minute of the official table.
    private func check(_ cities: [City], file: StaticString = #filePath, line: UInt = #line) throws {
        var utc = Calendar(identifier: .gregorian); utc.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        for city in cities {
            let place = PrayerLocation(latitude: city.lat, longitude: city.lon, timeZoneID: city.zone, countryCode: city.country, cityName: city.name)
            for row in city.days {
                let day = try XCTUnwrap(DayKey(string: row.date))
                let t = try XCTUnwrap(PrayerCalculator.times(on: day, at: place, method: place.automaticMethod, inRamadan: row.ramadan))
                let official = row.times.split(separator: " ").map { $0.split(separator: ":").compactMap { Int($0) } }
                XCTAssertEqual(official.count, 6)
                for (i, (name, ours)) in [("Fajr", t.fajr), ("sunrise", t.sunrise), ("Dhuhr", t.dhuhr), ("Asr", t.asr), ("Maghrib", t.maghrib), ("Isha", t.isha)].enumerated() {
                    let theirs = try XCTUnwrap(utc.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: official[i][0], minute: official[i][1])))
                        .addingTimeInterval(TimeInterval(-city.utcMinutes * 60))
                    let off = Int((ours.timeIntervalSince(theirs) / 60).rounded())
                    XCTAssertLessThanOrEqual(abs(off), 1, "\(city.name) \(row.date) \(name): \(off) min from the official time", file: file, line: line)
                }
            }
        }
    }

    func testSaudiCitiesMatchUmmAlQura() throws { try check(Self.saudi) }
    func testEgyptMatchesTheSurveyAuthority() throws { try check(Self.egypt) }
    func testTurkeyMatchesDiyanet() throws { try check(Self.turkey) }
    func testQatarMatchesTheCalendarHouse() throws { try check(Self.qatar) }
    func testJordanMatchesTheIftaaDepartment() throws { try check(Self.jordan) }
    func testMoroccoMatchesTheHabousMinistry() throws { try check(Self.morocco) }
    func testAlgeriaMatchesTheMinistry() throws { try check(Self.algeria) }
    func testOmanMatchesTheMinistry() throws { try check(Self.oman) }
    func testMalaysiaMatchesJakim() throws { try check(Self.malaysia) }
    func testBahrainMatchesTheOfficialAlmanacs() throws { try check(Self.bahrain) }

    /// Umm al-Qura: Isha is 120 minutes after Maghrib on every evening of Ramadan and 90 on the evenings either side,
    /// following the reader's own calendar when they move it or set 30 days.
    func testRamadanIshaFollowsTheReadersCalendar() throws {
        let zone = PrayerLocation.makkah.timeZone
        func long(_ cal: HijriCalendar) throws -> [String] {
            try (0..<36).compactMap { i in
                let day = DayKey(year: 2027, month: 2, day: 5).adding(days: i)
                let t = try XCTUnwrap(PrayerCalculator.times(on: day, at: .makkah, method: .ummAlQura, inRamadan: cal.date(for: day).month == HijriDate.ramadan))
                let gap = Int(t.isha.timeIntervalSince(t.maghrib) / 60)
                XCTAssertTrue(gap == 90 || gap == 120)
                return gap == 120 ? day.description : nil
            }
        }
        func assert(_ cal: HijriCalendar, _ first: String, _ last: String, _ count: Int, line: UInt = #line) throws {
            let days = try long(cal)
            XCTAssertEqual(days.first, first, line: line); XCTAssertEqual(days.last, last, line: line); XCTAssertEqual(days.count, count, line: line)
        }
        try assert(HijriCalendar(timeZone: zone), "2027-02-08", "2027-03-08", 29)
        try assert(HijriCalendar(adjustment: 1, timeZone: zone), "2027-02-07", "2027-03-07", 29)
        try assert(HijriCalendar(adjustment: -1, timeZone: zone), "2027-02-09", "2027-03-09", 29)
        try assert(HijriCalendar(timeZone: zone, ramadanLength: [1448: 30]), "2027-02-08", "2027-03-09", 30)
    }
}
