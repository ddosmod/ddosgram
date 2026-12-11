load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library")

# Feature module GGDDTweaks (DDOSGRAM): «Приватность › Устройство и геопозиция». The device model and
# system version in initConnection are sent by the extensions too, so their settings and handler are in
# GGFeaturesShared (Sources/DDTweaks); this module is the app's side: the menu and the location.
# May depend on everything below TelegramUI; never on TelegramUI or another GG<Feature> module
# (FOUNDATION_SPEC §1.1).
swift_library(
    name = "GGDDTweaks",
    module_name = "GGDDTweaks",
    srcs = glob([
        "Sources/**/*.swift",
    ]),
    copts = [
        "-warnings-as-errors",
    ],
    deps = [
        "//Ghostgram/GGCore:GGCore",
        "//Ghostgram/GGSettingsUI:GGSettingsUI",
        "//Ghostgram/Features/Shared:GGFeaturesShared",
        "//submodules/Display:Display",
        "//submodules/AccountContext:AccountContext",
        # Text input of the custom model, version and coordinates.
        "//submodules/PromptUI:PromptUI",
        # GGLocationHooks is compiled into DeviceLocationManager.
        "//submodules/DeviceLocationManager:DeviceLocationManager",
    ],
    visibility = [
        "//visibility:public",
    ],
)
