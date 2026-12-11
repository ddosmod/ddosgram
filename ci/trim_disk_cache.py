#!/usr/bin/env python3
"""Shrinks a Bazel --disk_cache directory to a size limit, deleting the least recently
used entries first (Bazel refreshes the mtime of an entry when it uses it). Run it while
no Bazel server writes to the directory. A missing entry is only a cache miss later.

  python3 ci/trim_disk_cache.py ~/bazel-cache/disk 6
"""

import os
import sys


def main():
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    root = os.path.expanduser(sys.argv[1])
    limit = int(float(sys.argv[2]) * 1024 ** 3)
    if not os.path.isdir(root):
        print('{} does not exist, nothing to trim'.format(root))
        return 0

    entries = []
    total = 0
    for directory, _, files in os.walk(root):
        for name in files:
            path = os.path.join(directory, name)
            try:
                stat = os.lstat(path)
            except OSError:
                continue
            entries.append((stat.st_mtime, stat.st_size, path))
            total += stat.st_size

    print('disk cache: {} files, {:.2f} GB, limit {:.2f} GB'.format(len(entries), total / 1024 ** 3, limit / 1024 ** 3))
    if total <= limit:
        return 0

    entries.sort()
    removed = 0
    for _, size, path in entries:
        if total <= limit:
            break
        try:
            os.remove(path)
        except OSError:
            continue
        total -= size
        removed += 1
    print('removed {} oldest files, now {:.2f} GB'.format(removed, total / 1024 ** 3))
    return 0


if __name__ == '__main__':
    sys.exit(main())
