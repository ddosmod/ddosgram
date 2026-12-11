// Compiled into DeviceLocationManager (filegroup //Ghostgram/GGHooks:DeviceLocationManagerHookSources).
// The user's own location as this app reads it. It reaches the app in two places, and both pass it
// through here: DeviceLocationManager (live location, the bot's location request, inline bots, Mini
// Apps, the weather sticker, the auto-night theme) and the map of LocationUI (the location picker's
// "send my current location" and the venues around it), which imports this module.

import Foundation
import CoreLocation
import GGCore

public enum GGLocationHooks {
    /// Transformer of a location fix before the app uses it (DDOSGRAM location spoofing). Only this
    /// app's copy changes: nothing is written to the system, other apps see the real location.
    /// Called on the queue of the caller (DeviceLocationManager's, the map's main queue): read
    /// settings snapshots only.
    public static let userLocation = GGHookPoint<(CLLocation) -> CLLocation>("location.userLocation")

    public static func transform(_ location: CLLocation) -> CLLocation {
        if GGLocationHooks.userLocation.isEmpty {
            return location
        }
        var result = location
        for handler in GGLocationHooks.userLocation.handlers {
            result = handler(result)
        }
        return result
    }
}
