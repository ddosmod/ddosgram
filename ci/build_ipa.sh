#!/bin/bash
# Builds the release IPA (release_arm64) with Make.py and collects it as DDOSGRAM.ipa, with the
# dSYMs as DDOSGRAM.DSYMs.zip. Used by the GitHub workflow and build-system/DDBuild.sh, after the
# configuration, signing keychain, Metal toolchain and GGPatches are in place.
#
#   DD_CONFIG=<config.json> DD_CODESIGN=<codesigning dir> DD_BUILD_NUMBER=<n> \
#   DD_CACHE_DIR=<bazel disk cache> DD_OUT=<output dir> [DD_LOG=<log file>] \
#       ci/build_ipa.sh [extra Make.py build args...]
#
# After bazel has built the IPA, Make.py checks it for App Store review (ICUImportCheck.py,
# JSCImportCheck.py: private API imports) and exits 1 if that fails. That does not matter for a
# sideloaded IPA, so such an IPA is still collected, with a warning, and the script succeeds.

set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

: "${DD_CONFIG:?}" "${DD_CODESIGN:?}" "${DD_BUILD_NUMBER:?}" "${DD_CACHE_DIR:?}" "${DD_OUT:?}"
LOG="${DD_LOG:-/tmp/ddosgram-build.log}"
BAZEL_IPA="bazel-bin/Telegram/Telegram.ipa"

annotate() { # level message
    if [ "${GITHUB_ACTIONS:-}" = true ]; then echo "::$1::$2"; else echo "$(printf '%s' "$1" | tr '[:lower:]' '[:upper:]'): $2"; fi
}

mkdir -p "$DD_OUT" "$(dirname "$LOG")"
rm -f "$DD_OUT/DDOSGRAM.ipa" "$DD_OUT/DDOSGRAM.DSYMs.zip"
echo "build      : $DD_BUILD_NUMBER (release_arm64), signing $DD_CODESIGN"
echo "log        : $LOG"

python3 -u build-system/Make/Make.py --overrideXcodeVersion \
    --cacheDir "$DD_CACHE_DIR" \
    build \
    --configurationPath "$DD_CONFIG" \
    --codesigningInformationPath "$DD_CODESIGN" \
    --buildNumber="$DD_BUILD_NUMBER" --configuration=release_arm64 \
    "$@" 2>&1 | tee "$LOG"
status=${PIPESTATUS[0]}

if [ "$status" != 0 ]; then
    if grep -q "Build completed successfully" "$LOG" && [ -f "$BAZEL_IPA" ]; then
        annotate warning "Make.py's App Store checks failed after bazel built the IPA (see the log above). They do not matter for sideloading; the IPA is collected anyway."
    else
        echo
        echo "BUILD FAILED (exit $status). Errors:"
        grep -E "^ERROR:|error: " "$LOG" | head -n 30
        annotate error "Build failed (exit $status): $(grep -E '^ERROR:|error: ' "$LOG" | head -n 1 | cut -c1-300)"
        exit "$status"
    fi
fi

[ -f "$BAZEL_IPA" ] || { annotate error "bazel reported success but $BAZEL_IPA is missing"; exit 1; }
cp -f "$BAZEL_IPA" "$DD_OUT/DDOSGRAM.ipa"

dsyms="$(mktemp -d)"
mkdir "$dsyms/DSYMs"
found_dsym=0
for dsym in bazel-bin/Telegram/*.dSYM; do
    [ -d "$dsym" ] || continue
    cp -R "$dsym" "$dsyms/DSYMs/"
    found_dsym=1
done
if [ "$found_dsym" = 1 ]; then
    out_abs="$(cd "$DD_OUT" && pwd)"
    (cd "$dsyms" && zip -qry "$out_abs/DDOSGRAM.DSYMs.zip" DSYMs) || annotate warning "could not zip the dSYMs"
else
    annotate warning "no dSYMs in bazel-bin/Telegram"
fi
rm -rf "$dsyms"

echo
echo "BUILD OK: $DD_OUT/DDOSGRAM.ipa ($(du -h "$DD_OUT/DDOSGRAM.ipa" | cut -f1))"
