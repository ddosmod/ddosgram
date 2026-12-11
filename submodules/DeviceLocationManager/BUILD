load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library")

swift_library(
    name = "DeviceLocationManager",
    module_name = "DeviceLocationManager",
    srcs = glob([
        "Sources/**/*.swift",
    ]) + [
        # GHOST: the user's own location as the app reads it (GGLocationHooks, DDOSGRAM location spoofing)
        "//Ghostgram/GGHooks:DeviceLocationManagerHookSources",
    ],
    copts = [
        "-warnings-as-errors",
    ],
    deps = [
        "//submodules/SSignalKit/SwiftSignalKit:SwiftSignalKit",
        # GHOST: hook points
        "//Ghostgram/GGCore:GGCore",
    ],
    visibility = [
        "//visibility:public",
    ],
)
