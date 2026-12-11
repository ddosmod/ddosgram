import Foundation
import GGCore
import GGSettingsUI
import GGFeaturesShared

/// «Безопасность › Усиленная защита»: one row in the Security category that opens the screen. On it
/// the master switch, and while it is on, the six protections, each in its own section with its
/// explanation as the footer (as in the old DDOSGRAM settings). The sections of the protections are
/// empty, so hidden, while the master is off.
enum GGProtectionMenu {
    static let tab = GGMenuTabID("security.enhancedProtection")

    private static let mainSection = GGMenuSectionID("protection.main")
    private static let iosWarningSection = GGMenuSectionID("protection.iosWarning")
    private static let hardenedBrowserSection = GGMenuSectionID("protection.hardenedBrowser")
    private static let safeImageFormatsSection = GGMenuSectionID("protection.safeImageFormats")
    private static let botWidgetsSection = GGMenuSectionID("protection.botWidgets")
    private static let strangersModeSection = GGMenuSectionID("protection.strangersMode")
    private static let riskyFilesSection = GGMenuSectionID("protection.riskyFiles")

    static func register() {
        let screen: GGMenuScreenID = .tab(GGProtectionMenu.tab)

        GGMenuRegistry.register(
            tab: GGMenuTabDescriptor(
                id: GGProtectionMenu.tab,
                parent: .category(.security),
                title: { GGStrings.Protection.Menu.title },
                searchKeywords: { [GGStrings.Protection.Menu.keywords] }
            ),
            linkIn: .securityTabs,
            // After «Аккаунты» (400); 200 stays free for «Двойное дно».
            order: 500,
            subtitle: { GGStrings.Protection.Menu.info },
            icon: .system("lock.shield"),
            label: { _ in
                return GGProtectionSettings.enabled.value ? GGStrings.Protection.Menu.on : GGStrings.Protection.Menu.off
            }
        )

        GGMenuRegistry.register(section: GGMenuSectionDescriptor(id: GGProtectionMenu.mainSection, screen: screen, order: 100, footer: { _ in GGStrings.Protection.Menu.enableFooter }))
        GGMenuRegistry.register(section: GGMenuSectionDescriptor(id: GGProtectionMenu.iosWarningSection, screen: screen, order: 200, footer: { _ in GGProtectionIOSVersion.statusText() }))
        GGMenuRegistry.register(section: GGMenuSectionDescriptor(id: GGProtectionMenu.hardenedBrowserSection, screen: screen, order: 300, footer: { _ in GGStrings.Protection.HardenedBrowser.footer }))
        GGMenuRegistry.register(section: GGMenuSectionDescriptor(id: GGProtectionMenu.safeImageFormatsSection, screen: screen, order: 400, footer: { _ in GGStrings.Protection.SafeImageFormats.footer }))
        GGMenuRegistry.register(section: GGMenuSectionDescriptor(id: GGProtectionMenu.botWidgetsSection, screen: screen, order: 500, footer: { _ in GGStrings.Protection.BotWidgets.footer }))
        GGMenuRegistry.register(section: GGMenuSectionDescriptor(id: GGProtectionMenu.strangersModeSection, screen: screen, order: 600, footer: { _ in GGStrings.Protection.StrangersMode.footer }))
        GGMenuRegistry.register(section: GGMenuSectionDescriptor(id: GGProtectionMenu.riskyFilesSection, screen: screen, order: 700, footer: { _ in GGStrings.Protection.RiskyFiles.footer }))

        GGMenuRegistry.register(GGMenuRow(
            id: "protection.enabled",
            section: GGProtectionMenu.mainSection,
            order: 100,
            title: { GGStrings.Protection.Menu.title },
            kind: .toggle(.global(GGProtectionSettings.enabled))
        ))

        // The protections show only while the master is on: with it off none of them acts.
        let isMasterOn: (GGMenuContext) -> Bool = { _ in
            return GGProtectionSettings.enabled.value
        }
        GGMenuRegistry.register(GGMenuRow(
            id: "protection.iosWarning",
            section: GGProtectionMenu.iosWarningSection,
            order: 100,
            title: { GGStrings.Protection.IosWarning.title },
            kind: .toggle(.global(GGProtectionSettings.iosWarning)),
            isVisible: isMasterOn
        ))
        GGMenuRegistry.register(GGMenuRow(
            id: "protection.hardenedBrowser",
            section: GGProtectionMenu.hardenedBrowserSection,
            order: 100,
            title: { GGStrings.Protection.HardenedBrowser.title },
            kind: .toggle(.global(GGProtectionSettings.hardenedBrowser)),
            isVisible: isMasterOn
        ))
        GGMenuRegistry.register(GGMenuRow(
            id: "protection.safeImageFormats",
            section: GGProtectionMenu.safeImageFormatsSection,
            order: 100,
            title: { GGStrings.Protection.SafeImageFormats.title },
            kind: .toggle(.global(GGProtectionSettings.safeImageFormats)),
            isVisible: isMasterOn
        ))
        GGMenuRegistry.register(GGMenuRow(
            id: "protection.disableBotWidgets",
            section: GGProtectionMenu.botWidgetsSection,
            order: 100,
            title: { GGStrings.Protection.BotWidgets.title },
            kind: .toggle(.global(GGProtectionSettings.disableBotWidgets)),
            isVisible: isMasterOn
        ))
        GGMenuRegistry.register(GGMenuRow(
            id: "protection.strangersMode",
            section: GGProtectionMenu.strangersModeSection,
            order: 100,
            title: { GGStrings.Protection.StrangersMode.title },
            kind: .toggle(.global(GGProtectionSettings.strangersMode)),
            isVisible: isMasterOn
        ))
        GGMenuRegistry.register(GGMenuRow(
            id: "protection.riskyFileWarning",
            section: GGProtectionMenu.riskyFilesSection,
            order: 100,
            title: { GGStrings.Protection.RiskyFiles.title },
            kind: .toggle(.global(GGProtectionSettings.riskyFileWarning)),
            isVisible: isMasterOn
        ))
    }
}
