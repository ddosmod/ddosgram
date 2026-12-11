import Foundation
import TelegramCore
import GGCore

// DDOSGRAM «Устройство и геопозиция», the part every process needs: the device model and system
// version sent in initConnection. The app, the notification service, the share extension and Siri
// each start their own network, and all of them read the same App Group values, so the session in
// Settings › Devices does not flip between the real and the spoofed device. The menu and the
// location part are in //Ghostgram/Features/DDTweaks (app only).

/// A device the app can present itself as. The values are in the form the official apps send:
/// iOS sends the bare version, Android "SDK <level>".
public struct GGDDDevicePreset: Equatable {
    public let id: String
    public let title: String
    public let deviceModel: String
    public let systemVersion: String

    public init(id: String, title: String, deviceModel: String, systemVersion: String) {
        self.id = id
        self.title = title
        self.deviceModel = deviceModel
        self.systemVersion = systemVersion
    }
}

/// What initConnection reports while device spoofing is on. A nil field keeps the real value.
public struct GGDDSpoofedDevice: Equatable {
    public let deviceModel: String?
    public let systemVersion: String?
}

public enum GGDDTweaksSharedSettings {
    /// The preset id of «Своё»: the model and version come from the two custom settings.
    public static let customDevicePresetId = "custom"

    public static let devicePresets: [GGDDDevicePreset] = [
        GGDDDevicePreset(id: "iphone15promax", title: "iPhone 15 Pro Max", deviceModel: "iPhone 15 Pro Max", systemVersion: "18.6.2"),
        GGDDDevicePreset(id: "galaxys23", title: "Samsung Galaxy S23", deviceModel: "Samsung SM-S911B", systemVersion: "SDK 34"),
        GGDDDevicePreset(id: "pixel8pro", title: "Google Pixel 8 Pro", deviceModel: "Google Pixel 8 Pro", systemVersion: "SDK 35"),
        GGDDDevicePreset(id: "xiaomi14", title: "Xiaomi 14", deviceModel: "Xiaomi 23127PN0CG", systemVersion: "SDK 34")
    ]

    /// Off by default. Read when an account's network starts, so a change applies after a restart
    /// (`.requiresRestart`: the menu says so under the switch and the preset).
    public static let deviceSpoof = GGSetting<Bool>("ddTweaks.deviceSpoof", default: false, scope: .appGroup, flags: [.extensions, .requiresRestart])
    /// An id of `devicePresets` or `customDevicePresetId`.
    public static let devicePreset = GGSetting<String>("ddTweaks.devicePreset", default: "iphone15promax", scope: .appGroup, flags: [.extensions, .requiresRestart])
    /// «Своё»: an empty value keeps the real one.
    public static let customDeviceModel = GGSetting<String>("ddTweaks.customDeviceModel", default: "", scope: .appGroup, flags: [.extensions, .requiresRestart])
    public static let customSystemVersion = GGSetting<String>("ddTweaks.customSystemVersion", default: "", scope: .appGroup, flags: [.extensions, .requiresRestart])

    /// Longest custom value accepted by the menu; initConnection strings are short on the server too.
    public static let customValueLimit = 64

    static func declare() {
        let _ = GGDDTweaksSharedSettings.deviceSpoof
        let _ = GGDDTweaksSharedSettings.devicePreset
        let _ = GGDDTweaksSharedSettings.customDeviceModel
        let _ = GGDDTweaksSharedSettings.customSystemVersion
    }

    public static func preset(id: String) -> GGDDDevicePreset? {
        return GGDDTweaksSharedSettings.devicePresets.first(where: { $0.id == id })
    }

    /// nil while device spoofing is off, or «Своё» is chosen with both fields empty.
    public static func spoofedDevice() -> GGDDSpoofedDevice? {
        if !GGDDTweaksSharedSettings.deviceSpoof.value {
            return nil
        }
        let presetId = GGDDTweaksSharedSettings.devicePreset.value
        if presetId == GGDDTweaksSharedSettings.customDevicePresetId {
            let model = GGDDTweaksSharedSettings.customDeviceModel.value.trimmingCharacters(in: .whitespacesAndNewlines)
            let systemVersion = GGDDTweaksSharedSettings.customSystemVersion.value.trimmingCharacters(in: .whitespacesAndNewlines)
            if model.isEmpty && systemVersion.isEmpty {
                return nil
            }
            return GGDDSpoofedDevice(deviceModel: model.isEmpty ? nil : model, systemVersion: systemVersion.isEmpty ? nil : systemVersion)
        }
        let preset = GGDDTweaksSharedSettings.preset(id: presetId) ?? GGDDTweaksSharedSettings.devicePresets[0]
        return GGDDSpoofedDevice(deviceModel: preset.deviceModel, systemVersion: preset.systemVersion)
    }
}

public enum GGDDTweaksShared {
    /// Called from `GGFeaturesShared.registerForApp()` and `.registerForExtension()`.
    public static func register() {
        GGDDTweaksSharedSettings.declare()

        GGNetworkHooks.initConnection.register({ parameters, _ in
            guard let device = GGDDTweaksSharedSettings.spoofedDevice() else {
                return
            }
            if let deviceModel = device.deviceModel {
                parameters.deviceModel = deviceModel
            }
            if let systemVersion = device.systemVersion {
                parameters.systemVersion = systemVersion
            }
        }, order: 100)
    }
}
