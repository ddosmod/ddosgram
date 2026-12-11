import Foundation
import CoreLocation
import DeviceLocationManager
import GGCore

/// A place the location can be moved to; its title is a GGStrings accessor.
struct GGDDCityPreset {
    let id: String
    let latitude: Double
    let longitude: Double
    let title: () -> String
}

/// Location spoofing: the user's own location, as this app reads it, is replaced by a city or by
/// coordinates (`GGLocationHooks.userLocation`). A point picked on the map by hand is not touched,
/// nothing is written to the system, other apps see the real location. App only: no extension
/// reads the user's location.
enum GGDDTweaksLocation {
    static let customPlaceId = "custom"

    static let cities: [GGDDCityPreset] = [
        GGDDCityPreset(id: "riga", latitude: 56.9496, longitude: 24.1052, title: { GGStrings.DdTweaks.Location.City.riga }),
        GGDDCityPreset(id: "moscow", latitude: 55.7558, longitude: 37.6173, title: { GGStrings.DdTweaks.Location.City.moscow }),
        GGDDCityPreset(id: "kyiv", latitude: 50.4501, longitude: 30.5234, title: { GGStrings.DdTweaks.Location.City.kyiv }),
        GGDDCityPreset(id: "berlin", latitude: 52.52, longitude: 13.405, title: { GGStrings.DdTweaks.Location.City.berlin }),
        GGDDCityPreset(id: "newYork", latitude: 40.7128, longitude: -74.006, title: { GGStrings.DdTweaks.Location.City.newYork })
    ]

    static let latitudeRange: ClosedRange<Double> = -90.0 ... 90.0
    static let longitudeRange: ClosedRange<Double> = -180.0 ... 180.0

    /// Off by default.
    static let enabled = GGSetting<Bool>("ddTweaks.locationSpoof", default: false)
    /// An id of `cities` or `customPlaceId`.
    static let place = GGSetting<String>("ddTweaks.locationPlace", default: "riga")
    /// «Свои координаты». Start at Riga, so choosing them never sends 0, 0.
    static let latitude = GGSetting<Double>("ddTweaks.latitude", default: 56.9496)
    static let longitude = GGSetting<Double>("ddTweaks.longitude", default: 24.1052)

    static func register() {
        let _ = GGDDTweaksLocation.enabled
        let _ = GGDDTweaksLocation.place
        let _ = GGDDTweaksLocation.latitude
        let _ = GGDDTweaksLocation.longitude

        GGLocationHooks.userLocation.register({ location in
            return GGDDTweaksLocation.spoofed(location)
        }, order: 100)
    }

    /// nil while location spoofing is off (or the custom coordinates are out of range).
    static func coordinate() -> CLLocationCoordinate2D? {
        if !GGDDTweaksLocation.enabled.value {
            return nil
        }
        let placeId = GGDDTweaksLocation.place.value
        if placeId == GGDDTweaksLocation.customPlaceId {
            let latitude = GGDDTweaksLocation.latitude.value
            let longitude = GGDDTweaksLocation.longitude.value
            if !GGDDTweaksLocation.latitudeRange.contains(latitude) || !GGDDTweaksLocation.longitudeRange.contains(longitude) {
                return nil
            }
            return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        }
        let city = GGDDTweaksLocation.cities.first(where: { $0.id == placeId }) ?? GGDDTweaksLocation.cities[0]
        return CLLocationCoordinate2D(latitude: city.latitude, longitude: city.longitude)
    }

    /// The handler of `GGLocationHooks.userLocation`. Altitude, course and speed of the real fix
    /// would give it away, so they are reported as unknown; accuracy and time stay.
    static func spoofed(_ location: CLLocation) -> CLLocation {
        guard let coordinate = GGDDTweaksLocation.coordinate() else {
            return location
        }
        return CLLocation(
            coordinate: coordinate,
            altitude: 0.0,
            horizontalAccuracy: location.horizontalAccuracy,
            verticalAccuracy: -1.0,
            course: -1.0,
            speed: -1.0,
            timestamp: location.timestamp
        )
    }

    /// Accepts a comma as the decimal separator. nil for anything that is not a finite number.
    static func parseCoordinate(_ text: String) -> Double? {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        if normalized.isEmpty {
            return nil
        }
        guard let value = Double(normalized), value.isFinite else {
            return nil
        }
        return value
    }

    /// Up to six decimals (about 10 cm), a dot as the separator in every language.
    static func format(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 6
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}
