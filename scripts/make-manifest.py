#!/usr/bin/env python3
"""Writes latest.json (the update manifest format read by src/system/updates.nv)."""

import argparse
import base64
import datetime
import hashlib
import json
import os
import sys

PLATFORMS = {
    "linux_amd64": {
        "update": "linux-x86_64.AppImage",
        "extra": ["linux-amd64.deb", "linux-x86_64.rpm", "linux-x86_64.tar.gz"],
    },
    "linux_aarch64": {
        "update": "linux-arm64.AppImage",
        "extra": ["linux-arm64.deb", "linux-aarch64.rpm", "linux-arm64.tar.gz"],
    },
    "windows_x86_64": {
        "update": "win-x64.exe",
        "extra": ["win-x64.zip"],
    },
    "windows_arm64": {
        "update": "win-arm64.exe",
        "extra": ["win-arm64.zip"],
    },
    "macos_arm64": {
        "update": "mac-arm64.zip",
        "extra": ["mac-arm64.dmg"],
    },
}


def describe_file(filepath):
    digest = hashlib.sha512()
    with open(filepath, "rb") as fh:
        while True:
            chunk = fh.read(1024 * 1024)
            if not chunk:
                break
            digest.update(chunk)
    return {
        "name": os.path.basename(filepath),
        "size": os.path.getsize(filepath),
        "sha512": base64.b64encode(digest.digest()).decode("ascii"),
    }


def main():
    parser = argparse.ArgumentParser(description="Generate VoltLauncher latest.json update manifest.")
    parser.add_argument("--dir", required=True, help="Directory containing built release assets")
    parser.add_argument("--version", required=True, help="Release version (without leading v)")
    parser.add_argument("--out", required=True, help="Output manifest file path")
    parser.add_argument("--notes", default="", help="Optional release notes summary")
    args = parser.parse_args()

    version = args.version.strip().lstrip("v")
    release_date = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    platforms = {}

    for platform_key, spec in PLATFORMS.items():
        candidates = [spec["update"], *spec["extra"]]
        existing = []
        for suffix in candidates:
            candidate = os.path.join(args.dir, f"VoltLauncher-{version}-{suffix}")
            if os.path.isfile(candidate):
                existing.append(candidate)
        if not existing:
            print(f"- {platform_key}: no assets found, skipped")
            continue
        described = [describe_file(path) for path in existing]
        platforms[platform_key] = {
            "version": version,
            "releaseDate": release_date,
            "update": described[0],
            "files": described,
        }
        print(f"+ {platform_key}: {', '.join(item['name'] for item in described)}")

    if not platforms:
        sys.exit(f"make-manifest.py: no packages for {version} found in {args.dir}")

    manifest = {
        "product": "volt-launcher",
        "version": version,
        "releaseDate": release_date,
        "platforms": platforms,
    }
    if args.notes:
        manifest["notes"] = args.notes

    with open(args.out, "w", encoding="utf-8") as fh:
        json.dump(manifest, fh, indent=2)
        fh.write("\n")
    print(f"wrote {args.out}")


if __name__ == "__main__":
    main()
