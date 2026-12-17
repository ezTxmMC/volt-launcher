#!/usr/bin/env python3
"""Reads or updates VoltLauncher's version across project.nv, src/main.nv, and src/core/state.nv."""

import argparse
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROJECT_FILE = os.path.join(ROOT, "project.nv")
MAIN_FILE = os.path.join(ROOT, "src", "main.nv")
STATE_FILE = os.path.join(ROOT, "src", "core", "state.nv")


def read_version():
    with open(PROJECT_FILE, "r", encoding="utf-8") as fh:
        content = fh.read()
    match = re.search(r'(?m)^version\s+"([^"]+)"', content)
    if not match:
        sys.exit(f"set-version.py: no version line found in {PROJECT_FILE}")
    return match.group(1)


def replace_required(filepath, pattern, replacement):
    with open(filepath, "r", encoding="utf-8") as fh:
        original = fh.read()
    updated, count = re.subn(pattern, replacement, original)
    if count == 0:
        sys.exit(f"set-version.py: pattern {pattern!r} matched 0 times in {filepath}")
    with open(filepath, "w", encoding="utf-8") as fh:
        fh.write(updated)


def write_version(version):
    clean = version.strip().lstrip("v")
    if not clean:
        sys.exit("set-version.py: empty version")
    replace_required(PROJECT_FILE, r'(?m)^(version\s+")[^"]+(")', rf'\g<1>{clean}\g<2>')
    replace_required(MAIN_FILE, r'(core\.setAppVersion\(")[^"]+("\))', rf'\g<1>{clean}\g<2>')
    replace_required(STATE_FILE, r'(?m)^(private\s+final\s+VERSION\s*=\s*")[^"]+(")', rf'\g<1>{clean}\g<2>')
    print(f"set version to {clean}")


def main():
    parser = argparse.ArgumentParser(description="Read or update VoltLauncher version.")
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--get", action="store_true", help="Print the current version from project.nv")
    group.add_argument("--set", metavar="VERSION", help="Set the version in project.nv, src/main.nv, and src/core/state.nv")
    args = parser.parse_args()

    if args.get:
        print(read_version())
        return
    write_version(args.set)


if __name__ == "__main__":
    main()
