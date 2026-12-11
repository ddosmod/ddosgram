load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library")

# Feature module GGProtection: «Усиленная защита» (DDOSGRAM's Enhanced Protection, ported from its
# Swiftgram 13.2.1 base). Settings and the safe image formats, which the extensions apply too, live in
# GGFeaturesShared (Sources/Protection). May depend on everything below TelegramUI; never on TelegramUI
# or another GG<Feature> module (FOUNDATION_SPEC §1.1).
swift_library(
    name = "GGProtection",
    module_name = "GGProtection",
    srcs = glob([
        "Sources/**/*.swift",
    ]),
    copts = [
        "-warnings-as-errors",
    ],
    deps = [
        "//Ghostgram/GGCore:GGCore",
        "//Ghostgram/GGHooks:GGHooks",
        "//Ghostgram/GGSettingsUI:GGSettingsUI",
        "//Ghostgram/Features/Shared:GGFeaturesShared",
        "//submodules/SSignalKit/SwiftSignalKit:SwiftSignalKit",
        "//submodules/Display:Display",
        "//submodules/TelegramCore:TelegramCore",
        "//submodules/TelegramPresentationData:TelegramPresentationData",
        # The points (Preferences/) are compiled into it; MediaAutoDownloadPeerType.
        "//submodules/TelegramUIPreferences:TelegramUIPreferences",
        "//submodules/AccountContext:AccountContext",
        # textAlertController(context:…) for the outdated iOS alert.
        "//submodules/PresentationDataUtils:PresentationDataUtils",
    ],
    visibility = [
        "//visibility:public",
    ],
)

# The points of «Усиленная защита», compiled INTO TelegramUIPreferences (like
# //Ghostgram/GGHooks:ImageCompressionHookSources into ImageCompression): it is the lowest module every
# call site already depends on, and the media point needs its MediaAutoDownloadPeerType.
filegroup(
    name = "TelegramUIPreferencesSources",
    srcs = glob(["Preferences/**/*.swift"]),
    visibility = ["//visibility:public"],
)
