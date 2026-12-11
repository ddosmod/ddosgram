#!/usr/bin/env python3
"""Writes the Make.py build configuration of DDOSGRAM from the API_ID and API_HASH
environment variables (your own, from https://my.telegram.org/apps). Every DDOSGRAM build
(the GitHub workflow, build-system/DDBuild.sh) uses a file written by this script, so no
other api_id can slip in.

  API_ID=... API_HASH=... python3 ci/write_config.py <output.json> [--bundle-id ...] [--team-id ...]

The team id must match the signing profiles: C67CF9S4VU for ci/fake-codesigning.
"""

import argparse
import json
import os
import re
import sys

OFFICIAL_API_ID = '8'
OFFICIAL_API_HASH = '7245de8e747a0d6fbe11f7cc14fcc0bb'


def fail(message):
    # An annotation on the run's summary page when running in GitHub Actions.
    prefix = '::error::' if os.environ.get('GITHUB_ACTIONS') == 'true' else 'ERROR: '
    print(prefix + message, file=sys.stderr)
    sys.exit(1)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('output')
    parser.add_argument('--bundle-id', default='com.ddosgram.app')
    parser.add_argument('--team-id', default='C67CF9S4VU')
    args = parser.parse_args()

    api_id = os.environ.get('API_ID', '').strip()
    api_hash = os.environ.get('API_HASH', '').strip()
    missing = [name for name, value in (('API_ID', api_id), ('API_HASH', api_hash)) if not value]
    if missing:
        fail('{} not set. Take your own api_id and api_hash from https://my.telegram.org/apps '
             '(GitHub: repository secrets API_ID and API_HASH; a Mac: export API_ID=... API_HASH=...)'.format(
                 ' and '.join(missing) + (' is' if len(missing) == 1 else ' are')))
    if not re.fullmatch(r'[1-9][0-9]*', api_id):
        fail('API_ID must be a number')
    if not re.fullmatch(r'[0-9a-fA-F]{32}', api_hash):
        fail('API_HASH must be 32 hex characters')
    if api_id == OFFICIAL_API_ID or api_hash.lower() == OFFICIAL_API_HASH:
        fail('API_ID/API_HASH are the official Telegram app\'s; use your own from https://my.telegram.org/apps')
    if not re.fullmatch(r'[A-Z0-9]{10}', args.team_id):
        fail('team id must be 10 characters, A-Z and 0-9')
    if not re.fullmatch(r'[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+', args.bundle_id):
        fail('bundle id {!r} is not a reverse-DNS identifier'.format(args.bundle_id))

    config = {
        'bundle_id': args.bundle_id,
        'api_id': api_id,
        'api_hash': api_hash,
        'team_id': args.team_id,
        'app_center_id': '0',
        'is_internal_build': 'false',
        'is_appstore_build': 'true',
        'appstore_id': '0',
        'app_specific_url_scheme': 'tg',
        'premium_iap_product_id': '',
        'enable_siri': False,
        'enable_icloud': False,
    }
    output = os.path.abspath(args.output)
    os.makedirs(os.path.dirname(output), exist_ok=True)
    # Owner-only: the file holds api_hash.
    fd = os.open(output, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, 'w') as file:
        json.dump(config, file, indent=2)
        file.write('\n')
    os.chmod(output, 0o600)
    print('config     : {} (bundle {}, team {}, api_id {})'.format(output, args.bundle_id, args.team_id, api_id))
    return 0


if __name__ == '__main__':
    sys.exit(main())
