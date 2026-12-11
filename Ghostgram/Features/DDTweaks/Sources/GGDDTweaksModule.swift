import Foundation
import GGCore

/// Entry point of the GGDDTweaks feature module (DDOSGRAM): device and location spoofing, ported
/// from DDOSGRAM 13.2.1. The device part runs in every process and is registered by
/// `GGFeaturesShared` (`GGDDTweaksShared`); this module adds the location and the menu.
public enum GGDDTweaksModule {
    /// Declares settings, menu rows and hook handlers. Called once on the main thread from
    /// `GGFeatures.registerAll()`, before `GGHookRegistry.freeze()`.
    public static func register() {
        GGDDTweaksLocation.register()
        GGDDTweaksMenu.register()
    }
}
