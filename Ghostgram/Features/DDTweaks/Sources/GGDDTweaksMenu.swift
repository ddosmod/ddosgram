import Foundation
import Display
import AccountContext
import PromptUI
import GGCore
import GGSettingsUI
import GGFeaturesShared

/// «Приватность › Устройство и геопозиция»: one tab with a section for the device and one for the
/// location. Every switch is a binding to a registry setting; the custom values are edited in a
/// prompt and shown as the row's label.
enum GGDDTweaksMenu {
    static let tab = GGMenuTabID("ddTweaks")
    static let deviceSection = GGMenuSectionID("ddTweaks.device")
    static let locationSection = GGMenuSectionID("ddTweaks.location")

    static func register() {
        GGMenuRegistry.register(
            tab: GGMenuTabDescriptor(
                id: GGDDTweaksMenu.tab,
                parent: .category(.privacy),
                title: { GGStrings.DdTweaks.Menu.title },
                searchKeywords: { [GGStrings.DdTweaks.Menu.keywords] }
            ),
            linkIn: .privacyTabs,
            // After «Визуальные замены» (300), before «Анонимный режим» (400).
            order: 350,
            subtitle: { GGStrings.DdTweaks.Menu.info },
            icon: .system("location"),
            label: { _ in
                let isOn = GGDDTweaksSharedSettings.deviceSpoof.value || GGDDTweaksLocation.enabled.value
                return isOn ? GGStrings.DdTweaks.Menu.on : GGStrings.DdTweaks.Menu.off
            }
        )
        GGDDTweaksMenu.registerDevice()
        GGDDTweaksMenu.registerLocation()
    }

    // MARK: Device

    private static func registerDevice() {
        let section = GGDDTweaksMenu.deviceSection
        GGMenuRegistry.register(section: GGMenuSectionDescriptor(id: section, screen: .tab(GGDDTweaksMenu.tab), order: 100, header: { GGStrings.DdTweaks.Device.header }, footer: { _ in GGStrings.DdTweaks.Device.footer }))

        let isOn: (GGMenuContext) -> Bool = { _ in
            return GGDDTweaksSharedSettings.deviceSpoof.value
        }
        let isCustom: (GGMenuContext) -> Bool = { _ in
            return GGDDTweaksSharedSettings.deviceSpoof.value && GGDDTweaksSharedSettings.devicePreset.value == GGDDTweaksSharedSettings.customDevicePresetId
        }

        GGMenuRegistry.register(GGMenuRow(
            id: "ddTweaks.deviceSpoof",
            section: section,
            order: 100,
            title: { GGStrings.DdTweaks.Device.enable },
            subtitle: { GGStrings.DdTweaks.Device.enableInfo },
            kind: .toggle(.global(GGDDTweaksSharedSettings.deviceSpoof)),
            searchKeywords: { [GGStrings.DdTweaks.Device.keywords] }
        ))

        var options: [GGMenuChoiceOption] = GGDDTweaksSharedSettings.devicePresets.map { preset -> GGMenuChoiceOption in
            let title = preset.title
            return GGMenuChoiceOption(value: preset.id, title: { title })
        }
        options.append(GGMenuChoiceOption(value: GGDDTweaksSharedSettings.customDevicePresetId, title: { GGStrings.DdTweaks.Device.custom }))
        GGMenuRegistry.register(GGMenuRow(
            id: "ddTweaks.devicePreset",
            section: section,
            order: 200,
            title: { GGStrings.DdTweaks.Device.preset },
            kind: .choice(.global(GGDDTweaksSharedSettings.devicePreset), options: options),
            isVisible: isOn
        ))

        GGMenuRegistry.register(GGDDTweaksMenu.deviceTextRow(id: "ddTweaks.customDeviceModel", order: 300, title: { GGStrings.DdTweaks.Device.model }, prompt: { GGStrings.DdTweaks.Device.modelPrompt }, setting: GGDDTweaksSharedSettings.customDeviceModel, isVisible: isCustom))
        GGMenuRegistry.register(GGDDTweaksMenu.deviceTextRow(id: "ddTweaks.customSystemVersion", order: 400, title: { GGStrings.DdTweaks.Device.systemVersion }, prompt: { GGStrings.DdTweaks.Device.systemVersionPrompt }, setting: GGDDTweaksSharedSettings.customSystemVersion, isVisible: isCustom))
    }

    /// A custom device value edited in a prompt. Empty keeps the real value («Настоящая»).
    private static func deviceTextRow(id: String, order: Int, title: @escaping () -> String, prompt: @escaping () -> String, setting: GGSetting<String>, isVisible: @escaping (GGMenuContext) -> Bool) -> GGMenuRow {
        return GGMenuRow(
            id: id,
            section: GGDDTweaksMenu.deviceSection,
            order: order,
            title: title,
            kind: .action({ context in
                context.present(promptController(context: context.context, text: prompt(), value: setting.value, placeholder: GGStrings.DdTweaks.Device.real, characterLimit: GGDDTweaksSharedSettings.customValueLimit, apply: { value in
                    if let value {
                        setting.set(value.trimmingCharacters(in: .whitespacesAndNewlines))
                    }
                }))
            }),
            isVisible: isVisible,
            label: { _ in
                let value = setting.value
                return value.isEmpty ? GGStrings.DdTweaks.Device.real : value
            }
        )
    }

    // MARK: Location

    private static func registerLocation() {
        let section = GGDDTweaksMenu.locationSection
        GGMenuRegistry.register(section: GGMenuSectionDescriptor(id: section, screen: .tab(GGDDTweaksMenu.tab), order: 200, header: { GGStrings.DdTweaks.Location.header }, footer: { _ in GGStrings.DdTweaks.Location.footer }))

        let isOn: (GGMenuContext) -> Bool = { _ in
            return GGDDTweaksLocation.enabled.value
        }
        let isCustom: (GGMenuContext) -> Bool = { _ in
            return GGDDTweaksLocation.enabled.value && GGDDTweaksLocation.place.value == GGDDTweaksLocation.customPlaceId
        }

        GGMenuRegistry.register(GGMenuRow(
            id: "ddTweaks.locationSpoof",
            section: section,
            order: 100,
            title: { GGStrings.DdTweaks.Location.enable },
            subtitle: { GGStrings.DdTweaks.Location.enableInfo },
            kind: .toggle(.global(GGDDTweaksLocation.enabled)),
            searchKeywords: { [GGStrings.DdTweaks.Location.keywords] }
        ))

        var options: [GGMenuChoiceOption] = GGDDTweaksLocation.cities.map { city -> GGMenuChoiceOption in
            return GGMenuChoiceOption(value: city.id, title: city.title)
        }
        options.append(GGMenuChoiceOption(value: GGDDTweaksLocation.customPlaceId, title: { GGStrings.DdTweaks.Location.custom }))
        GGMenuRegistry.register(GGMenuRow(
            id: "ddTweaks.locationPlace",
            section: section,
            order: 200,
            title: { GGStrings.DdTweaks.Location.place },
            kind: .choice(.global(GGDDTweaksLocation.place), options: options),
            isVisible: isOn
        ))

        GGMenuRegistry.register(GGDDTweaksMenu.coordinateRow(id: "ddTweaks.latitude", order: 300, title: { GGStrings.DdTweaks.Location.latitude }, prompt: { GGStrings.DdTweaks.Location.latitudePrompt }, setting: GGDDTweaksLocation.latitude, range: GGDDTweaksLocation.latitudeRange, isVisible: isCustom))
        GGMenuRegistry.register(GGDDTweaksMenu.coordinateRow(id: "ddTweaks.longitude", order: 400, title: { GGStrings.DdTweaks.Location.longitude }, prompt: { GGStrings.DdTweaks.Location.longitudePrompt }, setting: GGDDTweaksLocation.longitude, range: GGDDTweaksLocation.longitudeRange, isVisible: isCustom))
    }

    /// A custom coordinate edited in a prompt. A value that is not a number or out of range is not
    /// saved; a toast says so.
    private static func coordinateRow(id: String, order: Int, title: @escaping () -> String, prompt: @escaping () -> String, setting: GGSetting<Double>, range: ClosedRange<Double>, isVisible: @escaping (GGMenuContext) -> Bool) -> GGMenuRow {
        return GGMenuRow(
            id: id,
            section: GGDDTweaksMenu.locationSection,
            order: order,
            title: title,
            kind: .action({ context in
                context.present(promptController(context: context.context, text: prompt(), value: GGDDTweaksLocation.format(setting.value), characterLimit: 24, apply: { value in
                    guard let value else {
                        return
                    }
                    guard let parsed = GGDDTweaksLocation.parseCoordinate(value), range.contains(parsed) else {
                        context.presentToast(GGStrings.DdTweaks.Location.invalid)
                        return
                    }
                    setting.set(parsed)
                }))
            }),
            isVisible: isVisible,
            label: { _ in
                return GGDDTweaksLocation.format(setting.value)
            }
        )
    }
}
