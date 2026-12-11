#!/bin/bash
# Build a DDOSGRAM IPA (release_arm64) signed with your own Apple certificate.
#
#   build-system/GGBuildRelease.sh <buildNumber> [extra Make.py args...]
#
# Config:  build-system/ddosgram-configuration.json (gitignored keys, see GGBuild.sh; a Ghostgram-era
#          ghostgram-configuration.json is used when it is missing). Its team_id and bundle_id must
#          match the profiles.
# Signing: build-system/ddosgram-codesigning/{certs,profiles} (or the Ghostgram-era
#          ghostgram-codesigning): the certificate (.p12, empty password, already in your keychain)
#          and profiles for the app and its extensions. Gitignored; never commit it.
# Output:  build-output/ipa/DDOSGRAM.ipa
#
# For the fake-signed build that needs only API_ID / API_HASH, use build-system/DDBuild.sh.

set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

BUILD_NUMBER="${1:-}"
[ -n "$BUILD_NUMBER" ] || { echo "usage: $0 <buildNumber> [extra Make.py args...]" >&2; exit 2; }
shift

CONFIG="build-system/ddosgram-configuration.json"
[ -f "$CONFIG" ] || [ ! -f build-system/ghostgram-configuration.json ] || CONFIG="build-system/ghostgram-configuration.json"
CODESIGN="build-system/ddosgram-codesigning"
[ -d "$CODESIGN" ] || [ ! -d build-system/ghostgram-codesigning ] || CODESIGN="build-system/ghostgram-codesigning"
OUTPUT_DIR="build-output/ipa"
[ -f "$CONFIG" ] || { echo "ERROR: $CONFIG is missing." >&2; exit 1; }
[ -d "$CODESIGN/certs" ] && [ -d "$CODESIGN/profiles" ] || { echo "ERROR: $CODESIGN/{certs,profiles} is missing." >&2; exit 1; }

LOG="${GG_BUILD_LOG:-/tmp/ddosgram-build-release.log}"
echo "config     : $CONFIG"
echo "signing    : $CODESIGN"
echo "build      : $BUILD_NUMBER (release_arm64)"
echo "log        : $LOG"
echo

build-system/GGXcodeConfig.sh || exit 1
build-system/DDPatches.sh apply || exit 1

mkdir -p "$OUTPUT_DIR"
python3 build-system/Make/Make.py --overrideXcodeVersion \
    --cacheDir ~/telegram-bazel-cache \
    build \
    --configurationPath "$CONFIG" \
    --codesigningInformationPath "$CODESIGN" \
    --buildNumber="$BUILD_NUMBER" --configuration=release_arm64 \
    --outputBuildArtifactsPath "$OUTPUT_DIR" \
    "$@" 2>&1 | tee "$LOG"

status=${PIPESTATUS[0]}
echo
if [ "$status" = "0" ] && [ -f "$OUTPUT_DIR/Telegram.ipa" ]; then
    mv -f "$OUTPUT_DIR/Telegram.ipa" "$OUTPUT_DIR/DDOSGRAM.ipa"
    [ -f "$OUTPUT_DIR/Telegram.DSYMs.zip" ] && mv -f "$OUTPUT_DIR/Telegram.DSYMs.zip" "$OUTPUT_DIR/DDOSGRAM.DSYMs.zip"
    echo "BUILD OK: $OUTPUT_DIR/DDOSGRAM.ipa"
else
    echo "BUILD FAILED (exit $status), errors:"
    grep -E "^ERROR:|error: " "$LOG" | head -20
    [ "$status" = "0" ] && status=1
fi
exit "$status"
