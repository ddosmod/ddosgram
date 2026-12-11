import Foundation
import GGCore

/// The part of «Усиленная защита» that the extensions also link: the settings and the safe image
/// formats. Everything else (hook handlers, menu, the iOS warning) is the app's GGProtection module.
public enum GGProtectionShared {
    /// Called from `GGFeaturesShared.registerForApp()` and `.registerForExtension()`, after the
    /// settings files are loaded and before any account opens.
    public static func register() {
        GGProtectionSettings.declare()
        GGProtectionSafeImageFormats.applyIfNeeded()
    }
}
