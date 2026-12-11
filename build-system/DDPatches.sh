#!/bin/bash
# Applies (or takes back) the patches in build-system/GGPatches to their submodules: our changes
# inside submodules live as patches, since a submodule commit of ours would point at nothing upstream.
#
#   build-system/DDPatches.sh apply     each patch once per checkout; an applied one is left alone
#   build-system/DDPatches.sh revert    before `git submodule update`, so a moved submodule checks out
#
# Used by GGBuild.sh, GGBuildRelease.sh, DDBuild.sh and the GitHub workflow.

set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

mode="${1:-apply}"
case "$mode" in apply|revert) ;; *) echo "usage: $0 [apply|revert]" >&2; exit 2 ;; esac

patch_submodule() { # dir patch
    local dir="$1" patch="$2" abs_patch
    abs_patch="$(pwd)/$patch"
    if [ ! -e "$dir/.git" ]; then
        [ "$mode" = revert ] && return 0
        echo "ERROR: submodule $dir is not checked out: git submodule update --init --recursive" >&2
        exit 1
    fi
    if [ "$mode" = apply ]; then
        if git -C "$dir" apply --check "$abs_patch" 2> /dev/null; then
            git -C "$dir" apply "$abs_patch" && echo "patched    : $dir ($patch)"
        elif ! git -C "$dir" apply --reverse --check "$abs_patch" 2> /dev/null; then
            echo "ERROR: $patch neither applies nor is already applied: $dir changed, update the patch." >&2
            exit 1
        fi
    else
        if git -C "$dir" apply --reverse --check "$abs_patch" 2> /dev/null; then
            git -C "$dir" apply --reverse "$abs_patch" && echo "unpatched  : $dir ($patch)"
        fi
    fi
}

# rules_apple's strip action ignores --action_env (see GGXcodeConfig.sh).
patch_submodule build-system/bazel-rules/rules_apple build-system/GGPatches/rules_apple-strip-shell-env.patch
# Masks and the virtual camera in calls (W3-2): the frame hook in tgcalls' camera capturer.
patch_submodule submodules/TgVoipWebrtc/tgcalls build-system/GGPatches/tgcalls-call-camera-masks.patch
