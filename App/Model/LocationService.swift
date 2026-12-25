import CoreLocation
import Foundation
import Observation
import WirdCore

/// One-shot "where am I" for prayer times. Round before sending coordinates to Apple.
@MainActor
@Observable
final class LocationService: NSObject, CLLocationManagerDelegate {
    private var manager: CLLocationManager?
    private var geocoder: CLGeocoder?
    private var requested = false
    private var completion: ((PrayerLocation?) -> Void)?
    var locating: Bool { manager != nil }

    /// A fresh manager identifies each request, even if an old delegate callback is in flight. Not `asking`, it answers
    /// only with the permission already given.
    func locate(asking: Bool = true, _ completion: @escaping (PrayerLocation?) -> Void) {
        guard !locating else { return }
        let manager = CLLocationManager()
        self.manager = manager
        self.completion = completion
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        if manager.authorizationStatus == .notDetermined {
            guard asking else { return finish(nil, from: manager) }
            manager.requestWhenInUseAuthorization()
        } else {
            requestIfAllowed(manager)
        }
    }

    func cancel() {
        completion = nil
        manager?.delegate = nil
        manager?.stopUpdatingLocation()
        manager = nil
        requested = false
        geocoder?.cancelGeocode()
        geocoder = nil
    }

    private func requestIfAllowed(_ source: CLLocationManager) {
        guard source === manager else { return }
        switch source.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            guard !requested else { return }
            requested = true
            source.requestLocation()
        case .notDetermined: break
        default: finish(nil, from: source)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in
            guard manager === self.manager, self.geocoder == nil else { return }
            guard let location = locations.last else { self.finish(nil, from: manager); return }
            let latitude = PrayerLocation.roundedCoordinate(location.coordinate.latitude)
            let longitude = PrayerLocation.roundedCoordinate(location.coordinate.longitude)
            let coarse = CLLocation(latitude: latitude, longitude: longitude)
            let geocoder = CLGeocoder()
            self.geocoder = geocoder
            let place = try? await geocoder.reverseGeocodeLocation(coarse, preferredLocale: Locale(identifier: "ar")).first
            let fix = PrayerLocation.deviceFix(latitude: latitude, longitude: longitude,
                                               zone: place?.timeZone, countryCode: place?.isoCountryCode,
                                               cityName: place?.locality ?? place?.administrativeArea)
            self.finish(fix, from: manager)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in self.finish(nil, from: manager) }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in self.requestIfAllowed(manager) }
    }

    private func finish(_ fix: PrayerLocation?, from source: CLLocationManager) {
        guard source === manager else { return }
        let callback = completion
        cancel()
        callback?(fix)
    }
}

/// Cities to pick from without sharing location.
enum Cities {
    struct City: Identifiable, Hashable {
        let name: String
        let country: String
        let lat: Double
        let lon: Double
        let tz: String
        var id: String { name + country }
        var location: PrayerLocation {
            PrayerLocation(latitude: lat, longitude: lon, timeZoneID: tz, countryCode: country, cityName: name)
        }
    }

    static let all: [City] = [
        City(name: "الرياض", country: "SA", lat: 24.7136, lon: 46.6753, tz: "Asia/Riyadh"),
        City(name: "جدة", country: "SA", lat: 21.5433, lon: 39.1728, tz: "Asia/Riyadh"),
        City(name: "مكة المكرمة", country: "SA", lat: 21.4225, lon: 39.8262, tz: "Asia/Riyadh"),
        City(name: "المدينة المنورة", country: "SA", lat: 24.4686, lon: 39.6142, tz: "Asia/Riyadh"),
        City(name: "الدمام", country: "SA", lat: 26.4207, lon: 50.0888, tz: "Asia/Riyadh"),
        City(name: "الخبر", country: "SA", lat: 26.2172, lon: 50.1971, tz: "Asia/Riyadh"),
        City(name: "الطائف", country: "SA", lat: 21.2703, lon: 40.4158, tz: "Asia/Riyadh"),
        City(name: "بريدة", country: "SA", lat: 26.3260, lon: 43.9750, tz: "Asia/Riyadh"),
        City(name: "تبوك", country: "SA", lat: 28.3838, lon: 36.5550, tz: "Asia/Riyadh"),
        City(name: "أبها", country: "SA", lat: 18.2164, lon: 42.5053, tz: "Asia/Riyadh"),
        City(name: "حائل", country: "SA", lat: 27.5114, lon: 41.7208, tz: "Asia/Riyadh"),
        City(name: "جازان", country: "SA", lat: 16.8892, lon: 42.5511, tz: "Asia/Riyadh"),
        City(name: "نجران", country: "SA", lat: 17.4924, lon: 44.1277, tz: "Asia/Riyadh"),
        City(name: "دبي", country: "AE", lat: 25.2048, lon: 55.2708, tz: "Asia/Dubai"),
        City(name: "أبوظبي", country: "AE", lat: 24.4539, lon: 54.3773, tz: "Asia/Dubai"),
        City(name: "الشارقة", country: "AE", lat: 25.3463, lon: 55.4209, tz: "Asia/Dubai"),
        City(name: "العين", country: "AE", lat: 24.2075, lon: 55.7447, tz: "Asia/Dubai"),
        City(name: "الكويت", country: "KW", lat: 29.3759, lon: 47.9774, tz: "Asia/Kuwait"),
        City(name: "الدوحة", country: "QA", lat: 25.2854, lon: 51.5310, tz: "Asia/Qatar"),
        City(name: "المنامة", country: "BH", lat: 26.2235, lon: 50.5876, tz: "Asia/Bahrain"),
        City(name: "مسقط", country: "OM", lat: 23.5880, lon: 58.3829, tz: "Asia/Muscat"),
        City(name: "عمّان", country: "JO", lat: 31.9454, lon: 35.9284, tz: "Asia/Amman"),
        City(name: "القاهرة", country: "EG", lat: 30.0444, lon: 31.2357, tz: "Africa/Cairo"),
        City(name: "الإسكندرية", country: "EG", lat: 31.2001, lon: 29.9187, tz: "Africa/Cairo"),
        City(name: "بغداد", country: "IQ", lat: 33.3152, lon: 44.3661, tz: "Asia/Baghdad"),
        City(name: "البصرة", country: "IQ", lat: 30.5085, lon: 47.7804, tz: "Asia/Baghdad"),
        City(name: "دمشق", country: "SY", lat: 33.5138, lon: 36.2765, tz: "Asia/Damascus"),
        City(name: "بيروت", country: "LB", lat: 33.8938, lon: 35.5018, tz: "Asia/Beirut"),
        City(name: "القدس", country: "PS", lat: 31.7683, lon: 35.2137, tz: "Asia/Hebron"),
        City(name: "غزة", country: "PS", lat: 31.5017, lon: 34.4668, tz: "Asia/Gaza"),
        City(name: "صنعاء", country: "YE", lat: 15.3694, lon: 44.1910, tz: "Asia/Aden"),
        City(name: "الخرطوم", country: "SD", lat: 15.5007, lon: 32.5599, tz: "Africa/Khartoum"),
        City(name: "طرابلس", country: "LY", lat: 32.8872, lon: 13.1913, tz: "Africa/Tripoli"),
        City(name: "تونس", country: "TN", lat: 36.8065, lon: 10.1815, tz: "Africa/Tunis"),
        City(name: "الجزائر", country: "DZ", lat: 36.7538, lon: 3.0588, tz: "Africa/Algiers"),
        City(name: "الدار البيضاء", country: "MA", lat: 33.5731, lon: -7.5898, tz: "Africa/Casablanca"),
        City(name: "لندن", country: "GB", lat: 51.5074, lon: -0.1278, tz: "Europe/London"),
        City(name: "أوكلاند", country: "NZ", lat: -36.8485, lon: 174.7633, tz: "Pacific/Auckland"),
        City(name: "سيدني", country: "AU", lat: -33.8688, lon: 151.2093, tz: "Australia/Sydney"),
        City(name: "ديترويت", country: "US", lat: 42.3314, lon: -83.0458, tz: "America/Detroit"),
    ]
}
