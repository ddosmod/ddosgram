import Foundation
import GGCore

/// Settings of «Усиленная защита» (Enhanced Protection, DDOSGRAM).
///
/// The master switch is off by default and every protection under it is on by default, but a
/// protection acts only while the master is on: with the master off the app behaves exactly as
/// without the feature. Runtime code reads only the `is…Active` values below.
///
/// The master and «Безопасные форматы изображений» are App Group settings: the share and notification
/// service extensions restrict image decoding too (`GGProtectionSafeImageFormats`). The rest is read
/// by the app only.
public enum GGProtectionSettings {
    /// «Усиленная защита», the master switch.
    public static let enabled = GGSetting<Bool>("protection.enabled", default: false, scope: .appGroup, flags: [.extensions, .requiresRestart])
    /// Once a day: a warning when the running iOS is below the first release without known exploited bugs.
    public static let iosWarning = GGSetting<Bool>("protection.iosWarning", default: true)
    /// WebKit Lockdown Mode in the in-app browser, Mini Apps and Instant View embeds.
    public static let hardenedBrowser = GGSetting<Bool>("protection.hardenedBrowser", default: true)
    /// ImageIO decodes only JPEG, PNG, HEIC/HEIF, GIF and WebP (iOS 17.2+, after a restart).
    public static let safeImageFormats = GGSetting<Bool>("protection.safeImageFormats", default: true, scope: .appGroup, flags: [.extensions, .requiresRestart])
    /// Bot message widgets (HTML and JavaScript) are off, as under the server's kill switch.
    public static let disableBotWidgets = GGSetting<Bool>("protection.disableBotWidgets", default: true, flags: [.requiresRestart])
    /// Nothing from non-contacts downloads or plays by itself; in groups and channels videos and files
    /// download by themselves only from contacts.
    public static let strangersMode = GGSetting<Bool>("protection.strangersMode", default: true)
    /// A confirmation before PDF, font, RAW, Office, RTF and HTML documents open.
    public static let riskyFileWarning = GGSetting<Bool>("protection.riskyFileWarning", default: true)
    /// When the outdated iOS warning was last shown (seconds since 1970). Internal state.
    public static let iosWarningLastShown = GGSetting<Double>("protection.iosWarningLastShown", default: 0.0, flags: [.noExport])

    static func declare() {
        let _ = GGProtectionSettings.enabled
        let _ = GGProtectionSettings.iosWarning
        let _ = GGProtectionSettings.hardenedBrowser
        let _ = GGProtectionSettings.safeImageFormats
        let _ = GGProtectionSettings.disableBotWidgets
        let _ = GGProtectionSettings.strangersMode
        let _ = GGProtectionSettings.riskyFileWarning
        let _ = GGProtectionSettings.iosWarningLastShown
    }

    // MARK: Effective state (master and the protection's own switch)

    public static var isIOSWarningActive: Bool {
        return GGProtectionSettings.enabled.value && GGProtectionSettings.iosWarning.value
    }

    public static var isHardenedBrowserActive: Bool {
        return GGProtectionSettings.enabled.value && GGProtectionSettings.hardenedBrowser.value
    }

    public static var isSafeImageFormatsActive: Bool {
        return GGProtectionSettings.enabled.value && GGProtectionSettings.safeImageFormats.value
    }

    public static var isBotWidgetsBlockActive: Bool {
        return GGProtectionSettings.enabled.value && GGProtectionSettings.disableBotWidgets.value
    }

    public static var isStrangersModeActive: Bool {
        return GGProtectionSettings.enabled.value && GGProtectionSettings.strangersMode.value
    }

    public static var isRiskyFileWarningActive: Bool {
        return GGProtectionSettings.enabled.value && GGProtectionSettings.riskyFileWarning.value
    }
}
