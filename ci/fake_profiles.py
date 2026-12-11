#!/usr/bin/env python3
"""Fake provisioning profiles for CI and rented-Mac builds of DDOSGRAM.

Make.py cannot build for a device without a profile per bundle, and rules_apple refuses an
expired one. The upstream set in build-system/fake-codesigning is issued for
ph.telegra.Telegraph and expired on 2026-10-30. `generate` re-targets it to another bundle
id, gives it fresh dates and re-signs it as DER CMS with the self-signed SelfSigned.p12
(empty password), the way GenerateProfiles.py does with `security cms -S`, but with openssl
so it also runs on Linux. `check` decodes every profile, verifies identifiers, dates and the
developer certificate, and runs Make.py's own profile selection on the result. On macOS it
decodes with `security cms -D`, as rules_apple does.

Profiles made: the app and the six extensions Telegram/BUILD always embeds. Not made:
- WidgetRuntime: an Enhanced Security extension; Make.py embeds it only when its profile
  exists, and open-source builds go without it (widgets then run in the app).
- WatchApp, WatchExtension: used only by `Make.py build --embedWatchApp`.

  python3 ci/fake_profiles.py generate
  python3 ci/fake_profiles.py check
"""

import argparse
import datetime
import hashlib
import os
import plistlib
import shutil
import subprocess
import sys
import tempfile
import uuid

OLD_BUNDLE_ID = 'ph.telegra.Telegraph'
REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# Suffix of application-identifier after <team>.<bundle id> -> file name Make.py gives it
# (BuildConfiguration.copy_profiles_from_directory) and Telegram/BUILD reads.
EXPECTED_PROFILES = {
    '': 'Telegram',
    '.Share': 'Share',
    '.SiriIntents': 'Intents',
    '.NotificationContent': 'NotificationContent',
    '.NotificationService': 'NotificationService',
    '.Widget': 'Widget',
    '.BroadcastUpload': 'BroadcastUpload',
}

# Telegram/BUILD grants these only to the official ph.telegra.Telegraph. An extension
# without an entitlements file is signed with its profile's entitlements, so they are
# dropped from the profiles instead of being carried into the IPA.
DROPPED_ENTITLEMENTS = (
    'com.apple.developer.usernotifications.filtering',
)


def run(args, input_data=None):
    result = subprocess.run(args, input=input_data, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if result.returncode != 0:
        sys.stderr.write(result.stderr.decode('utf-8', 'replace'))
        raise SystemExit('command failed: {}'.format(' '.join(args)))
    return result.stdout


def openssl_pkcs12(p12_path, extra, required=True):
    # OpenSSL 3 needs -legacy for the RC2-40 bag in SelfSigned.p12; LibreSSL has no such flag.
    for legacy in (['-legacy'], []):
        result = subprocess.run(['openssl', 'pkcs12', '-in', p12_path, '-passin', 'pass:'] + legacy + extra,
                                stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        if result.returncode == 0 and result.stdout:
            return result.stdout
    if required:
        raise SystemExit('could not read {}'.format(p12_path))
    return None


def decode_profile(path):
    if sys.platform == 'darwin' and shutil.which('security'):
        return run(['security', 'cms', '-D', '-i', path])
    return run(['openssl', 'smime', '-verify', '-noverify', '-inform', 'DER', '-in', path])


def replace_strings(value, old, new):
    if isinstance(value, str):
        return value.replace(old, new)
    if isinstance(value, list):
        return [replace_strings(item, old, new) for item in value]
    if isinstance(value, dict):
        return {key: replace_strings(item, old, new) for key, item in value.items()}
    return value


def generate(args):
    source_profiles = os.path.join(args.source, 'profiles')
    source_certs = os.path.join(args.source, 'certs')
    p12_path = os.path.join(source_certs, 'SelfSigned.p12')
    dest_profiles = os.path.join(args.dest, 'profiles')
    dest_certs = os.path.join(args.dest, 'certs')

    for path in (dest_profiles, dest_certs):
        if os.path.exists(path):
            shutil.rmtree(path)
        os.makedirs(path)
    for name in ('SelfSigned.p12', 'Public.cer'):
        shutil.copyfile(os.path.join(source_certs, name), os.path.join(dest_certs, name))

    now = datetime.datetime.now(datetime.timezone.utc).replace(microsecond=0, tzinfo=None)
    expiration = now + datetime.timedelta(days=args.days)
    old_prefix = '{}.{}'.format(args.team_id, OLD_BUNDLE_ID)
    made = set()

    with tempfile.TemporaryDirectory() as temp_dir:
        cert_pem = os.path.join(temp_dir, 'cert.pem')
        key_pem = os.path.join(temp_dir, 'key.pem')
        with open(cert_pem, 'wb') as file:
            file.write(openssl_pkcs12(p12_path, ['-nokeys', '-clcerts']))
        with open(key_pem, 'wb') as file:
            file.write(openssl_pkcs12(p12_path, ['-nocerts', '-nodes']))
        os.chmod(key_pem, 0o600)
        cert_der = run(['openssl', 'x509', '-in', cert_pem, '-outform', 'DER'])

        for file_name in sorted(os.listdir(source_profiles)):
            if not file_name.endswith('.mobileprovision'):
                continue
            profile = plistlib.loads(run(['openssl', 'smime', '-verify', '-noverify', '-inform', 'DER',
                                          '-in', os.path.join(source_profiles, file_name)]))
            app_id = profile['Entitlements']['application-identifier']
            suffix = app_id[len(old_prefix):] if app_id.startswith(old_prefix) else None
            if suffix not in EXPECTED_PROFILES:
                print('{}: skipped ({})'.format(file_name, app_id))
                continue

            profile = replace_strings(profile, OLD_BUNDLE_ID, args.bundle_id)
            for key in DROPPED_ENTITLEMENTS:
                profile['Entitlements'].pop(key, None)
            profile['AppIDName'] = profile['AppIDName'].replace('Telegraph', args.app_name).replace('Telegram', args.app_name)
            profile['CreationDate'] = now
            profile['ExpirationDate'] = expiration
            profile['TimeToLive'] = args.days
            profile['UUID'] = str(uuid.uuid4())
            profile['DeveloperCertificates'] = [cert_der]
            profile.pop('DER-Encoded-Profile', None)

            out_name = EXPECTED_PROFILES[suffix] + '.mobileprovision'
            plist_path = os.path.join(temp_dir, out_name + '.plist')
            with open(plist_path, 'wb') as file:
                plistlib.dump(profile, file, fmt=plistlib.FMT_XML)
            run(['openssl', 'cms', '-sign', '-binary', '-nodetach', '-nosmimecap', '-md', 'sha256',
                 '-signer', cert_pem, '-inkey', key_pem, '-outform', 'DER',
                 '-in', plist_path, '-out', os.path.join(dest_profiles, out_name)])
            made.add(suffix)
            print('{}: {} until {}'.format(out_name, profile['Entitlements']['application-identifier'],
                                           expiration.isoformat()))

    missing = sorted(set(EXPECTED_PROFILES) - made)
    if missing:
        raise SystemExit('no source profile for: {}'.format(', '.join(old_prefix + item for item in missing)))
    return check(args)


def check_make_py_selection(args, profiles_dir):
    """Runs Make.py's own profile selection (BuildConfiguration.py) on the directory."""
    sys.path.insert(0, os.path.join(REPO_ROOT, 'build-system', 'Make'))
    import BuildConfiguration

    errors = []
    aps_environment = BuildConfiguration.resolve_aps_environment_from_directory(
        source_path=profiles_dir, team_id=args.team_id, bundle_id=args.bundle_id)
    if aps_environment is None:
        errors.append('Make.py finds no aps-environment for {}.{}'.format(args.team_id, args.bundle_id))
    with tempfile.TemporaryDirectory() as temp_dir:
        BuildConfiguration.copy_profiles_from_directory(
            source_path=profiles_dir, destination_path=temp_dir, team_id=args.team_id, bundle_id=args.bundle_id)
        selected = sorted(name[:-len('.mobileprovision')] for name in os.listdir(temp_dir))
    expected = sorted(EXPECTED_PROFILES.values())
    if selected != expected:
        errors.append('Make.py selects {}, expected {}'.format(selected, expected))
    else:
        print('Make.py selects {} profiles, aps-environment {}'.format(len(selected), aps_environment))
    return errors


def check(args):
    profiles_dir = os.path.join(args.dest, 'profiles')
    certs_dir = os.path.join(args.dest, 'certs')
    cert_der = run(['openssl', 'x509', '-inform', 'DER', '-in', os.path.join(certs_dir, 'Public.cer'), '-outform', 'DER'])
    cert_sha1 = hashlib.sha1(cert_der).hexdigest().upper()
    prefix = '{}.{}'.format(args.team_id, args.bundle_id)
    group = 'group.' + args.bundle_id
    now = datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None)
    errors = []
    found = {}

    # Some openssl builds cannot read the legacy p12 (the macOS job imports it with `security`).
    p12_cert = openssl_pkcs12(os.path.join(certs_dir, 'SelfSigned.p12'), ['-nokeys', '-clcerts'], required=False)
    if p12_cert is None:
        print('note: openssl cannot read SelfSigned.p12 here, comparing against Public.cer only')
    elif run(['openssl', 'x509', '-outform', 'DER'], input_data=p12_cert) != cert_der:
        errors.append('SelfSigned.p12 and Public.cer hold different certificates')

    for file_name in sorted(os.listdir(profiles_dir)):
        if not file_name.endswith('.mobileprovision'):
            continue
        path = os.path.join(profiles_dir, file_name)
        profile = plistlib.loads(decode_profile(path))
        entitlements = profile['Entitlements']
        app_id = entitlements['application-identifier']
        suffix = app_id[len(prefix):] if app_id.startswith(prefix) else None

        def fail(message):
            errors.append('{}: {}'.format(file_name, message))

        if suffix not in EXPECTED_PROFILES:
            fail('unexpected application-identifier {}'.format(app_id))
        elif suffix in found:
            fail('second profile for {} (first: {})'.format(app_id, found[suffix]))
        else:
            found[suffix] = file_name
            if file_name != EXPECTED_PROFILES[suffix] + '.mobileprovision':
                fail('should be named {}.mobileprovision'.format(EXPECTED_PROFILES[suffix]))
        if profile['TeamIdentifier'] != [args.team_id] or entitlements.get('com.apple.developer.team-identifier') != args.team_id:
            fail('team is not {}'.format(args.team_id))
        if entitlements.get('com.apple.security.application-groups') != [group]:
            fail('app groups are {}, not [{}]'.format(entitlements.get('com.apple.security.application-groups'), group))
        if OLD_BUNDLE_ID in plistlib.dumps(profile).decode('utf-8'):
            fail('still mentions ' + OLD_BUNDLE_ID)
        for key in DROPPED_ENTITLEMENTS:
            if key in entitlements:
                fail('carries {}'.format(key))
        if not profile['CreationDate'] <= now < profile['ExpirationDate']:
            fail('not valid now ({} .. {})'.format(profile['CreationDate'], profile['ExpirationDate']))
        if (profile['ExpirationDate'] - now).days < args.min_days_left:
            fail('expires in less than {} days'.format(args.min_days_left))
        certs = [hashlib.sha1(item).hexdigest().upper() for item in profile['DeveloperCertificates']]
        if certs != [cert_sha1]:
            fail('DeveloperCertificates {} do not match SelfSigned.p12 {}'.format(certs, cert_sha1))
        if suffix == '' and 'aps-environment' not in entitlements:
            fail('main profile has no aps-environment (Make.py would stop)')
        if sys.platform != 'darwin':
            # Full signature check with the self-signed certificate as the only trust anchor.
            with tempfile.NamedTemporaryFile(suffix='.pem') as ca_file:
                ca_file.write(run(['openssl', 'x509', '-inform', 'DER', '-in', os.path.join(certs_dir, 'Public.cer')]))
                ca_file.flush()
                run(['openssl', 'cms', '-verify', '-binary', '-inform', 'DER', '-in', path,
                     '-CAfile', ca_file.name, '-purpose', 'any', '-out', os.devnull])
        print('{}: {} expires {} cert {}'.format(file_name, app_id, profile['ExpirationDate'].isoformat(), certs[0][:8]))

    missing = sorted(set(EXPECTED_PROFILES) - set(found))
    if missing:
        errors.append('missing profiles for: {}'.format(', '.join(prefix + item for item in missing)))
    if not errors:
        errors += check_make_py_selection(args, profiles_dir)
    if errors:
        print('\n'.join(errors), file=sys.stderr)
        return 1
    print('OK: {} profiles for {}, app group {}, signing certificate SHA-1 {}'.format(len(found), prefix, group, cert_sha1))
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('command', choices=['generate', 'check'])
    parser.add_argument('--source', default=os.path.join(REPO_ROOT, 'build-system/fake-codesigning'),
                        help='generate: the upstream fake codesigning folder')
    parser.add_argument('--dest', default=os.path.join(REPO_ROOT, 'ci/fake-codesigning'))
    parser.add_argument('--bundle-id', default='com.ddosgram.app')
    parser.add_argument('--team-id', default='C67CF9S4VU', help="the fake certificate's team")
    parser.add_argument('--app-name', default='DDOSGRAM')
    parser.add_argument('--days', type=int, default=3650, help='validity of generated profiles')
    parser.add_argument('--min-days-left', type=int, default=1, help='check: fail if a profile expires sooner')
    args = parser.parse_args()
    return generate(args) if args.command == 'generate' else check(args)


if __name__ == '__main__':
    sys.exit(main())
