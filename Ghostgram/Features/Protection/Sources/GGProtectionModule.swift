import Foundation
import SwiftSignalKit
import Display
import TelegramCore
import TelegramPresentationData
import TelegramUIPreferences
import AccountContext
import PresentationDataUtils
import GGCore
import GGHooks
import GGFeaturesShared

/// Entry point of the GGProtection feature module: «Усиленная защита» (Enhanced Protection), DDOSGRAM's
/// safeguards against the iOS exploit chains of 2025-2026, ported from its Swiftgram base.
///
/// Settings and the safe image formats are in GGFeaturesShared (`Sources/Protection/`, registered
/// before this module, also in the extensions). Here: the handlers of the points compiled into
/// TelegramUIPreferences (`Preferences/GGProtectionHooks.swift`), the outdated iOS warning and the menu.
/// Every handler answers from the settings snapshot; with the master switch off they all answer like
/// an empty point, i.e. upstream.
public enum GGProtectionModule {
    /// Called once on the main thread from `GGFeatures.registerAll()`, before `GGHookRegistry.freeze()`.
    public static func register() {
        assert(Thread.isMainThread)
        GGProtectionMenu.register()

        // «Защищённый браузер»: WebKit Lockdown Mode (iOS 16+) for every new web view.
        GGProtectionHooks.hardensWebContent.register({
            return GGProtectionSettings.isHardenedBrowserActive
        })

        // «Отключить виджеты ботов»: the local kill switch, read when an app configuration arrives.
        GGProtectionHooks.disablesMessageWidgets.register({
            return GGProtectionSettings.isBotWidgetsBlockActive
        })

        // «Режим незнакомцев».
        GGProtectionHooks.blocksAutomaticMedia.register({ peerType, media in
            if !GGProtectionSettings.isStrangersModeActive {
                return false
            }
            return GGProtectionPolicy.strangersModeBlocks(peerType: peerType, media: media)
        })

        // «Предупреждать об опасных файлах».
        GGProtectionHooks.documentWarning.register({ mimeType, fileName in
            if !GGProtectionSettings.isRiskyFileWarningActive {
                return nil
            }
            if !GGProtectionPolicy.isRiskyDocument(mimeType: mimeType, fileName: fileName) {
                return nil
            }
            let typeName = GGProtectionPolicy.documentTypeName(mimeType: mimeType, fileName: fileName)
            return GGProtectionDocumentWarning(title: GGStrings.Protection.Alert.riskyFileTitle, text: GGStrings.Protection.Alert.riskyFileText(type: typeName))
        })

        // «Предупреждать об устаревшей iOS»: once the account's tab bar is there.
        GGLifecycleHooks.rootControllersDidLoad.register({ context, _ in
            GGProtectionIOSWarning.presentIfNeeded(context: context)
        })
    }
}

/// The outdated iOS alert, at most once per 24 hours.
enum GGProtectionIOSWarning {
    private static let interval: Double = 24.0 * 60.0 * 60.0

    static func presentIfNeeded(context: AccountContext) {
        if !GGProtectionSettings.isIOSWarningActive {
            return
        }
        if !GGProtectionIOSVersion.isOutdated() {
            return
        }
        let now = Date().timeIntervalSince1970
        let lastShown = GGProtectionSettings.iosWarningLastShown.value
        if lastShown > 0.0 && lastShown <= now && now - lastShown < GGProtectionIOSWarning.interval {
            return
        }
        GGProtectionSettings.iosWarningLastShown.set(now)

        Queue.mainQueue().after(1.5, { [weak context] in
            guard let context = context else {
                return
            }
            let presentationData = context.sharedContext.currentPresentationData.with { $0 }
            let current = GGProtectionIOSVersion.currentString()
            let text: String
            if let minimum = GGProtectionIOSVersion.minimumSafeString() {
                text = GGStrings.Protection.Alert.iosText(version: current, minimum: minimum)
            } else {
                text = GGStrings.Protection.Alert.iosTextUnsupported(version: current)
            }
            let controller = textAlertController(context: context, title: GGStrings.Protection.Alert.iosTitle, text: text, actions: [
                TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})
            ])
            context.sharedContext.mainWindow?.present(controller, on: .root)
        })
    }
}
