#!/bin/bash
# Build DDOSGRAM for the simulator (debug_sim_arm64), with bazel's progress visible.
#
#   build-system/GGBuild.sh [extra Make.py args...]      e.g. --continueOnError
#
# Config: build-system/ddosgram-configuration.json (gitignored, holds api_id / api_hash /
# team_id; the committed template is ddosgram-configuration.example.json). A Ghostgram-era
# build-system/ghostgram-configuration.json is used when the DDOSGRAM one is missing.
# Signing: the simulator ignores signatures, but Make.py still resolves aps-environment from a
# profile whose application-identifier is <team_id>.<bundle_id>. Taken from the first of
# build-system/ddosgram-codesigning, build-system/ghostgram-codesigning (both gitignored) and
# ci/fake-codesigning (com.ddosgram.app, team C67CF9S4VU) that has profiles; GG_CODESIGN overrides.
# For a device IPA use build-system/DDBuild.sh.
#
# Do not pipe this through grep: bazel's "[N / TOTAL] <action>" line is the only progress
# indicator. The full output goes to the log named below.

set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

CONFIG="build-system/ddosgram-configuration.json"
[ -f "$CONFIG" ] || [ ! -f build-system/ghostgram-configuration.json ] || CONFIG="build-system/ghostgram-configuration.json"
[ -f "$CONFIG" ] || { echo "ERROR: $CONFIG is missing: copy ddosgram-configuration.example.json and fill in the keys." >&2; exit 1; }

CODESIGN="${GG_CODESIGN:-}"
if [ -z "$CODESIGN" ]; then
    for candidate in build-system/ddosgram-codesigning build-system/ghostgram-codesigning ci/fake-codesigning; do
        if [ -d "$candidate/profiles" ]; then CODESIGN="$candidate"; break; fi
    done
fi

LOG="${GG_BUILD_LOG:-/tmp/ddosgram-build.log}"
echo "config     : $CONFIG"
echo "signing    : $CODESIGN"
echo "log        : $LOG"
echo

build-system/GGXcodeConfig.sh || exit 1

# Our changes inside submodules live as patches (build-system/GGPatches).
build-system/DDPatches.sh apply || exit 1

# GG_PATCHES_ONLY=1: stop after the Xcode pin and the patches.
[ "${GG_PATCHES_ONLY:-0}" = "1" ] && exit 0

python3 build-system/Make/Make.py --overrideXcodeVersion \
    --cacheDir ~/telegram-bazel-cache \
    build \
    --configurationPath "$CONFIG" \
    --codesigningInformationPath "$CODESIGN" \
    --buildNumber=1 --configuration=debug_sim_arm64 \
    "$@" 2>&1 | tee "$LOG"

# PIPESTATUS[0] is Make.py's status; [1] would be tee's, which is always 0.
status=${PIPESTATUS[0]}
echo
if [ "$status" = "0" ]; then
    echo "BUILD OK"
else
    echo "BUILD FAILED (exit $status), errors:"
    grep -E "^ERROR:|error: " "$LOG" | head -20
fi
exit "$status"
