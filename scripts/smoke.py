#!/usr/bin/env python3
"""Host smoke test for the unified VoltLauncher binary (--selftest + live --api-only checks)."""

import argparse
import json
import os
import shutil
import socket
import subprocess
import sys
import tempfile
import time
import urllib.request


def free_port():
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
        sock.bind(("127.0.0.1", 0))
        return sock.getsockname()[1]


def request_json(base_url, token, method, endpoint, body=None):
    data = None if body is None else json.dumps(body).encode("utf-8")
    req = urllib.request.Request(
        base_url + endpoint,
        data=data,
        method=method,
        headers={"X-Volt-Token": token, "Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=15) as resp:
        return resp.status, json.loads(resp.read().decode("utf-8"))


def run_selftest(binary, data_dir):
    res = subprocess.run([binary, "--selftest", "--data-dir", data_dir], capture_output=True, text=True, timeout=30)
    print(res.stdout.strip())
    if res.returncode != 0:
        sys.exit(f"smoke.py: --selftest failed (rc={res.returncode}):\n{res.stderr}")


def run_api_smoke(binary, data_dir, expect_version):
    port = free_port()
    token = "smoke0123456789abcdef0123456789a"
    proc = subprocess.Popen(
        [binary, "--api-only", "--port", str(port), "--token", token, "--data-dir", data_dir],
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
    )
    try:
        base_url = f"http://127.0.0.1:{port}/api"
        health = None
        for _ in range(60):
            try:
                status, health = request_json(base_url, token, "GET", "/health")
                if status == 200:
                    break
            except Exception:
                time.sleep(0.1)
        if not health:
            sys.exit("smoke.py: --api-only server did not respond on /api/health")

        if expect_version and health.get("version") != expect_version:
            sys.exit(f"smoke.py: expected version {expect_version!r}, got {health.get('version')!r}")

        for endpoint in ["/settings", "/profiles", "/providers", "/news/volt", "/syncpacks", "/java", "/accounts"]:
            status, _ = request_json(base_url, token, "GET", endpoint)
            assert status == 200, f"GET {endpoint} returned {status}"

        status, profile = request_json(
            base_url, token, "POST", "/profiles",
            {"name": "CI Smoke", "minecraftVersion": "1.21.4", "loader": "fabric"},
        )
        assert status == 201, f"POST /profiles returned {status}"
        profile_id = profile["id"]

        status, patched = request_json(base_url, token, "PATCH", f"/profiles/{profile_id}", {"memoryMb": 2048})
        assert status == 200 and patched.get("memoryMb") == 2048

        status, job = request_json(
            base_url, token, "POST", f"/profiles/{profile_id}/switch-version",
            {"minecraftVersion": "1.21.4", "loader": "vanilla"},
        )
        assert status == 202
        final_job = None
        for _ in range(40):
            _, final_job = request_json(base_url, token, "GET", f"/jobs/{job['id']}")
            if final_job.get("state") in ("done", "failed", "cancelled"):
                break
            time.sleep(0.15)
        assert final_job and final_job.get("state") == "done", f"switch-version failed: {final_job}"

        status, _ = request_json(base_url, token, "DELETE", f"/profiles/{profile_id}")
        assert status == 200
        print(f"smoke.py: API smoke passed (version={health.get('version')})")
    finally:
        proc.terminate()
        try:
            proc.wait(timeout=5)
        except subprocess.TimeoutExpired:
            proc.kill()


def main():
    parser = argparse.ArgumentParser(description="Run VoltLauncher selftest and API smoke checks.")
    parser.add_argument("--binary", default="./volt-launcher", help="Path to volt-launcher executable")
    parser.add_argument("--expect-version", default="", help="Assert /api/health reports this version")
    args = parser.parse_args()

    temp_dir = tempfile.mkdtemp(prefix="volt-smoke-")
    try:
        run_selftest(args.binary, os.path.join(temp_dir, "selftest"))
        run_api_smoke(args.binary, os.path.join(temp_dir, "api"), args.expect_version)
    finally:
        shutil.rmtree(temp_dir, ignore_errors=True)


if __name__ == "__main__":
    main()
