#!/bin/bash
# Puts the signing certificates of a codesigning folder (certs/*.p12 with an empty password, the
# layout Make.py's --codesigningInformationPath reads) into a keychain of their own, on the user's
# keychain search list, so that rules_apple finds them by the SHA-1 their profiles name and codesign
# uses them without a prompt (over SSH too). Make.py itself imports nothing for a local build.
#
#   ci/signing_keychain.sh <codesigning dir> [keychain path]
#
# Default keychain: ~/Library/Keychains/ddosgram-signing.keychain-db, reused by later runs.
# DD_KEYCHAIN_PASSWORD sets its password (default: a fixed one, since it holds only build
# certificates; CI passes a random one). Ends by checking that every profile's certificate is a
# codesigning identity on the search list.

set -euo pipefail
cd "$(dirname "$0")/.."

dir="${1:?usage: ci/signing_keychain.sh <codesigning dir> [keychain path]}"
keychain="${2:-$HOME/Library/Keychains/ddosgram-signing.keychain-db}"
password="${DD_KEYCHAIN_PASSWORD:-ddosgram-signing}"

[ -d "$dir/certs" ] && [ -d "$dir/profiles" ] || { echo "ERROR: $dir/certs or $dir/profiles is missing." >&2; exit 1; }
case "$keychain" in /*) ;; *) keychain="$(pwd)/$keychain" ;; esac

if [ ! -f "$keychain" ]; then
    security create-keychain -p "$password" "$keychain"
fi
security unlock-keychain -p "$password" "$keychain"
# No auto-lock: a release build runs for hours.
security set-keychain-settings "$keychain"

# A second import of the same item fails with "already exists"; that is fine.
import_item() {
    local output
    if ! output="$(security import "$@" -k "$keychain" 2>&1)"; then
        case "$output" in
            *"already exists"*) ;;
            *) echo "$output" >&2; return 1 ;;
        esac
    fi
}
found_p12=0
for p12 in "$dir"/certs/*.p12; do
    [ -f "$p12" ] || continue
    import_item "$p12" -f pkcs12 -P "" -T /usr/bin/codesign -T /usr/bin/security
    found_p12=1
done
[ "$found_p12" = 1 ] || { echo "ERROR: no .p12 in $dir/certs." >&2; exit 1; }
# Apple's intermediate, for a real distribution certificate (Make.py's ImportCertificates.py imports it too).
import_item build-system/AppleWWDRCAG3.cer
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$password" "$keychain" > /dev/null

# Prepend the keychain to the search list unless it is there.
listed=0
search_list=()
while IFS= read -r line; do
    line="$(printf '%s' "$line" | sed -e 's/^[[:space:]]*"//' -e 's/"[[:space:]]*$//')"
    [ -n "$line" ] || continue
    [ "$line" = "$keychain" ] && listed=1
    search_list+=("$line")
done < <(security list-keychains -d user)
if [ "$listed" = 0 ]; then
    if [ "${#search_list[@]}" -gt 0 ]; then
        security list-keychains -d user -s "$keychain" "${search_list[@]}"
    else
        security list-keychains -d user -s "$keychain"
    fi
fi

# rules_apple decodes each profile with `security cms -D` and signs with the first of its
# DeveloperCertificates that `security find-identity -p codesigning` lists (not -v: an untrusted
# self-signed identity is fine).
python3 - "$dir/profiles" <<'PY'
import hashlib, os, plistlib, subprocess, sys
profiles = sys.argv[1]
identities = subprocess.run(['security', 'find-identity', '-p', 'codesigning'],
                            capture_output=True, text=True, check=True).stdout
missing = []
for name in sorted(os.listdir(profiles)):
    if not name.endswith('.mobileprovision'):
        continue
    data = subprocess.run(['security', 'cms', '-D', '-i', os.path.join(profiles, name)],
                          capture_output=True, check=True).stdout
    shas = [hashlib.sha1(c).hexdigest().upper() for c in plistlib.loads(data)['DeveloperCertificates']]
    if not any(sha in identities for sha in shas):
        missing.append('{} (certificate {})'.format(name, ', '.join(shas)))
if missing:
    sys.exit('ERROR: no signing identity on the keychain search list for: ' + '; '.join(missing))
print('signing    : every profile has its identity in the keychain')
PY
echo "keychain   : $keychain"
