#!/bin/bash
# Makes sure Xcode's Metal compiler runs before bazel starts. The app compiles .metal shaders, and
# since Xcode 26 the Metal toolchain is a separate download that lives in a cryptex disk image.
# Steps, each only if the previous left `xcrun metal` unusable:
#   1. run it once: a working toolchain gets mounted now, not lazily by ~17 parallel MetalCompile
#      actions at once, which race (build-system/Make/TartBuild.py, _guest_preamble);
#   2. download it (`xcodebuild -downloadComponent MetalToolchain`);
#   3. mount its cryptex and point Xcode's `metal` stub at the real compiler, as TartBuild.py does
#      (needs sudo; tried without a password prompt).
#
#   ci/metal_toolchain.sh        uses the Xcode of DEVELOPER_DIR / xcode-select

set -uo pipefail

metal_ok() { xcrun metal --version > /dev/null 2>&1; }
report() { echo "metal      : $(xcrun metal --version 2>&1 | head -n 1)"; }

if metal_ok; then report; exit 0; fi

echo "metal      : not usable, downloading the Metal toolchain"
xcodebuild -downloadComponent MetalToolchain || true
if metal_ok; then report; exit 0; fi

mount_point=/Volumes/MetalToolchainCryptex
if [ ! -d "$mount_point" ]; then
    dmg="$(ls -t /System/Library/AssetsV2/com_apple_MobileAsset_MetalToolchain/*.asset/AssetData/Restore/*.dmg 2> /dev/null | head -n 1)"
    if [ -n "$dmg" ]; then
        hdiutil attach "$dmg" -mountpoint "$mount_point" -nobrowse -quiet || true
    fi
fi
real_metal="$mount_point/Metal.xctoolchain/usr/bin/metal"
stub="$(xcode-select -p)/Toolchains/XcodeDefault.xctoolchain/usr/bin/metal"
if [ -x "$real_metal" ] && ! metal_ok; then
    sudo -n ln -sf "$real_metal" "$stub" 2> /dev/null || true
fi
if metal_ok; then report; exit 0; fi

echo "ERROR: the Metal toolchain does not work, and the app has Metal shaders." >&2
echo "  Try: xcodebuild -downloadComponent MetalToolchain   (or Xcode > Settings > Components)" >&2
if [ -x "$real_metal" ]; then
    echo "  then: sudo ln -sf '$real_metal' '$stub'" >&2
fi
exit 1
