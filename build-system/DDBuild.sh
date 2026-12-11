#!/bin/bash
# One-command DDOSGRAM build on a Mac: a release IPA signed with the fake certificate in
# ci/fake-codesigning, to be re-signed (Sideloadly, zsign, ...) before it installs.
#
#   export API_ID=<your api_id> API_HASH=<your api_hash>     # https://my.telegram.org/apps
#   build-system/DDBuild.sh [extra Make.py build args...]    # e.g. --continueOnError
#
# Needs an Apple silicon Mac with Xcode 27.1 (versions.json) installed, its license accepted.
# Output: build-output/ipa/DDOSGRAM.ipa and DDOSGRAM.DSYMs.zip. A repeat run rebuilds only what
# changed: bazel's output tree stays in this checkout's output base, and the disk cache in
# ~/telegram-bazel-cache.
#
# Optional environment:
#   DD_BUILD_NUMBER      build number (default: commit count + build_number_offset)
#   DD_CODESIGN          a folder with certs/*.p12 (empty password) and profiles/ of your own
#   DD_TEAM_ID           its team (default C67CF9S4VU, the fake certificate's)
#   DD_BUNDLE_ID         default com.ddosgram.app
#   DD_CACHE_DIR         bazel disk cache (default ~/telegram-bazel-cache)
#   DD_SKIP_SUBMODULES=1 leave the submodules as they are

set -euo pipefail
cd "$(dirname "$0")/.."
started=$(date +%s)

die() { echo "ERROR: $*" >&2; exit 1; }
# plutil reads JSON too and needs no Xcode yet (/usr/bin/python3 may, without the command line tools).
json_field() {
    plutil -extract "$1" raw -o - versions.json 2> /dev/null \
        || python3 -c 'import json,sys; print(json.load(open("versions.json"))[sys.argv[1]])' "$1"
}
real_path() { (cd "$1" && pwd -P); }

# Machine
[ "$(uname -s)" = Darwin ] || die "this builds on macOS only."
[ "$(uname -m)" = arm64 ] || die "an Apple silicon Mac is needed (versions.json pins bazel for darwin-arm64)."
want_macos="$(json_field macos)"
want_xcode="$(json_field xcode)"
macos="$(sw_vers -productVersion)"
echo "macOS      : $macos (versions.json: $want_macos)"
if [ "${macos%%.*}" -lt "${want_macos%%.*}" ]; then
    echo "WARNING: versions.json expects macOS $want_macos; if Xcode $want_xcode does not run here, update macOS (softwareupdate --list)." >&2
fi

# Xcode: the selected one if it is $want_xcode(.x), else any /Applications/Xcode*.app that is.
xcode_version_of() { # developer dir
    /usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$1/../Info.plist" 2> /dev/null || true
}
developer_dir=""
seen=""
for candidate in "${DEVELOPER_DIR:-}" "$(xcode-select -p 2> /dev/null || true)" /Applications/Xcode*.app/Contents/Developer; do
    [ -n "$candidate" ] && [ -d "$candidate" ] || continue
    version="$(xcode_version_of "$candidate")"
    seen="$seen ${version:-?}($candidate)"
    case "$version" in
        "$want_xcode"|"$want_xcode".*) developer_dir="$candidate"; break ;;
    esac
done
[ -n "$developer_dir" ] || die "Xcode $want_xcode is not installed (found:${seen:- none}).
  Install it from https://developer.apple.com/download/all/ (or: xcodes install $want_xcode),
  then: sudo xcode-select -s /Applications/Xcode-$want_xcode.app"
export DEVELOPER_DIR="$developer_dir"
[ "$(real_path "$(xcode-select -p)")" = "$(real_path "$developer_dir")" ] || die "xcode-select does not follow DEVELOPER_DIR here; run: sudo xcode-select -s '$developer_dir'"
echo "xcode      : $(xcode_version_of "$developer_dir") ($developer_dir)"
if ! xcodebuild -license check > /dev/null 2>&1; then
    sudo -n xcodebuild -license accept 2> /dev/null || die "accept the Xcode license first: sudo xcodebuild -license accept"
fi
if ! xcodebuild -checkFirstLaunchStatus > /dev/null 2>&1; then
    sudo -n xcodebuild -runFirstLaunch 2> /dev/null || die "finish Xcode's first launch: sudo xcodebuild -runFirstLaunch"
fi
xcrun --sdk iphoneos --show-sdk-version > /dev/null 2>&1 || die "Xcode has no iOS SDK: xcodebuild -downloadPlatform iOS"

free_gb="$(df -g . | awk 'NR == 2 { print $4 }')"
echo "disk       : ${free_gb} GB free"
if [ "${free_gb:-0}" -lt 60 ]; then
    echo "WARNING: a first build needs roughly 60 GB (bazel outputs, toolchains: Rust, the 562 MB Lean release, wasi-sdk)." >&2
fi

# Sources
if [ "${DD_SKIP_SUBMODULES:-0}" != 1 ]; then
    [ -e .git ] || die "not a git checkout: clone the repository (submodules come with git)."
    build-system/DDPatches.sh revert
    git submodule sync --recursive > /dev/null
    git submodule update --init --recursive --depth 1 --jobs 4
fi

# Configuration, always from API_ID / API_HASH (ci/write_config.py refuses anything else).
CONFIG="build-system/ddosgram-configuration.json"
TEAM_ID="${DD_TEAM_ID:-C67CF9S4VU}"
BUNDLE_ID="${DD_BUNDLE_ID:-com.ddosgram.app}"
python3 ci/write_config.py "$CONFIG" --bundle-id "$BUNDLE_ID" --team-id "$TEAM_ID"

# Signing
CODESIGN="${DD_CODESIGN:-ci/fake-codesigning}"
if [ "$CODESIGN" = ci/fake-codesigning ]; then
    python3 ci/fake_profiles.py check --bundle-id "$BUNDLE_ID" --team-id "$TEAM_ID" > /dev/null \
        || { python3 ci/fake_profiles.py check --bundle-id "$BUNDLE_ID" --team-id "$TEAM_ID"; die "ci/fake-codesigning does not fit $TEAM_ID.$BUNDLE_ID (or has expired: python3 ci/fake_profiles.py generate)."; }
fi
ci/signing_keychain.sh "$CODESIGN"

# Toolchain and patches
ci/metal_toolchain.sh
build-system/GGXcodeConfig.sh
build-system/DDPatches.sh apply

if [ -n "${DD_BUILD_NUMBER:-}" ]; then
    build_number="$DD_BUILD_NUMBER"
else
    build_number=$(( $(git rev-list --count HEAD 2> /dev/null || echo 1) + $(cat build_number_offset) ))
fi

DD_CONFIG="$CONFIG" DD_CODESIGN="$CODESIGN" DD_BUILD_NUMBER="$build_number" \
DD_CACHE_DIR="${DD_CACHE_DIR:-$HOME/telegram-bazel-cache}" DD_OUT="build-output/ipa" \
DD_LOG="build-output/ddosgram-build.log" \
    ci/build_ipa.sh "$@"

elapsed=$(( $(date +%s) - started ))
echo
echo "IPA        : $(pwd)/build-output/ipa/DDOSGRAM.ipa"
echo "time       : $(( elapsed / 3600 ))h $(( elapsed % 3600 / 60 ))m"
