#!/usr/bin/env python3
"""Runs Pureline 2.0 checks across src/ (novus-lsp + .nvh + styles/app.css)."""

import json
import os
import re
import subprocess
import sys
from collections import Counter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BAD_SHORT = set("abcdefghlmnopqrstuvwxyz") - {"i", "j", "k"}
BAD_PLACEHOLDERS = {"tmp", "obj", "thing", "data2"}
MAX_FILES_PER_FOLDER = 10


def lsp_msg(payload):
    body = json.dumps(payload).encode("utf-8")
    return f"Content-Length: {len(body)}\r\n\r\n".encode("ascii") + body


def read_lsp(stream):
    header = b""
    while not header.endswith(b"\r\n\r\n"):
        byte = stream.read(1)
        if not byte:
            return None
        header += byte
    content_length = 0
    for line in header.decode("ascii", "replace").split("\r\n"):
        if line.lower().startswith("content-length:"):
            content_length = int(line.split(":", 1)[1].strip())
    return json.loads(stream.read(content_length).decode("utf-8", "replace"))


def collect_sources():
    nv_files = []
    nvh_files = []
    folder_counts = Counter()
    for dirpath, dirnames, filenames in os.walk(os.path.join(ROOT, "src")):
        dirnames.sort()
        rel_dir = os.path.relpath(dirpath, ROOT)
        for name in sorted(filenames):
            if name.endswith(".nv"):
                nv_files.append(os.path.join(dirpath, name))
                folder_counts[rel_dir] += 1
            elif name.endswith(".nvh"):
                nvh_files.append(os.path.join(dirpath, name))
                folder_counts[rel_dir] += 1
    return nv_files, nvh_files, folder_counts


def check_folder_density(folder_counts):
    violations = []
    for folder, count in sorted(folder_counts.items()):
        if count > MAX_FILES_PER_FOLDER:
            violations.append(f"{folder}: [PL-STRUCT-002] holds {count} files (max {MAX_FILES_PER_FOLDER})")
    return violations


def check_novus_lsp(nv_files):
    proc = subprocess.Popen(["novus-lsp"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    proc.stdin.write(lsp_msg({
        "jsonrpc": "2.0",
        "id": 1,
        "method": "initialize",
        "params": {
            "rootUri": "file://" + ROOT,
            "initializationOptions": {"pureline": {"enabled": True}},
            "capabilities": {"workspace": {"configuration": True}},
        },
    }))
    proc.stdin.flush()
    read_lsp(proc.stdout)
    proc.stdin.write(lsp_msg({"jsonrpc": "2.0", "method": "initialized", "params": {}}))
    proc.stdin.flush()

    msg = read_lsp(proc.stdout)
    if msg and msg.get("method") == "workspace/configuration":
        items = msg["params"].get("items", [])
        proc.stdin.write(lsp_msg({"jsonrpc": "2.0", "id": msg["id"], "result": [{"pureline": {"enabled": True}} for _ in items]}))
        proc.stdin.flush()

    violations = []
    for filepath in nv_files:
        uri = "file://" + filepath
        with open(filepath, "r", encoding="utf-8") as fh:
            text = fh.read()
        proc.stdin.write(lsp_msg({
            "jsonrpc": "2.0",
            "method": "textDocument/didOpen",
            "params": {"textDocument": {"uri": uri, "languageId": "novus", "version": 1, "text": text}},
        }))
        proc.stdin.flush()

        while True:
            incoming = read_lsp(proc.stdout)
            if not incoming:
                break
            if incoming.get("method") == "workspace/configuration":
                items = incoming["params"].get("items", [])
                proc.stdin.write(lsp_msg({"jsonrpc": "2.0", "id": incoming["id"], "result": [{"pureline": {"enabled": True}} for _ in items]}))
                proc.stdin.flush()
                continue
            if incoming.get("method") == "textDocument/publishDiagnostics" and incoming["params"].get("uri") == uri:
                rel = os.path.relpath(filepath, ROOT)
                for diag in incoming["params"].get("diagnostics", []):
                    if diag.get("source") != "pureline":
                        continue
                    code = str(diag.get("code", ""))
                    sev = diag.get("severity", 0)
                    line = diag["range"]["start"]["line"] + 1
                    # Enforce PL-STRUCT-002, PL-CF-002, PL-NAME-001, and PL-FN-001 sev=2 (>50 lines).
                    # Heuristic review notices (PL-STRUCT-001, PL-FN-001 sev=4) follow PL-STRUCT-003 Cohesion over Size.
                    if code in ("PL-STRUCT-002", "PL-CF-002", "PL-NAME-001") or (code == "PL-FN-001" and sev <= 2):
                        violations.append(f"{rel}:{line} [{code}] {diag.get('message', '')}")
                break

    proc.stdin.write(lsp_msg({"jsonrpc": "2.0", "id": 2, "method": "shutdown", "params": None}))
    proc.stdin.write(lsp_msg({"jsonrpc": "2.0", "method": "exit", "params": None}))
    proc.stdin.flush()
    try:
        proc.wait(timeout=5)
    except subprocess.TimeoutExpired:
        proc.kill()
    return violations


def check_nvh_files(nvh_files):
    violations = []
    for filepath in nvh_files:
        rel = os.path.relpath(filepath, ROOT)
        with open(filepath, "r", encoding="utf-8") as fh:
            lines = fh.readlines()
        in_nv = False
        code_lines = []
        for idx, line in enumerate(lines, 1):
            if "<?nv" in line and "?>" in line:
                code_lines.append((idx, line[line.index("<?nv") + 4 : line.index("?>")]))
                continue
            if "<?nv" in line:
                in_nv = True
                continue
            if "?>" in line and in_nv:
                in_nv = False
                continue
            if in_nv:
                code_lines.append((idx, line))

        method_name = None
        method_start = 0
        method_depth = 0
        depth = 0
        for idx, line in code_lines:
            stripped = line.strip()
            if stripped.startswith("//"):
                continue
            no_str = re.sub(r'"(?:\\.|[^"\\])*"', '""', line)
            code_part = no_str.split("//")[0]
            comment_part = no_str.split("//", 1)[1] if "//" in no_str else ""

            if re.search(r"\belse\b", code_part) and "pureline:allow-else" not in comment_part and "pureline-ignore" not in comment_part:
                violations.append(f"{rel}:{idx} [PL-CF-002] avoidable else in .nvh logic")
            for match in re.finditer(r"\b(?:var\s+|for\s*\(\s*)([a-zA-Z_][a-zA-Z0-9_]*)\b", code_part):
                if match.group(1) in BAD_SHORT or match.group(1) in BAD_PLACEHOLDERS:
                    violations.append(f"{rel}:{idx} [PL-NAME-001] short/placeholder name '{match.group(1)}'")
            m_fn = re.match(r"^method\s+([a-zA-Z_][a-zA-Z0-9_]*)\s*\(([^)]*)\)", stripped)
            if m_fn and method_name is None:
                method_name = m_fn.group(1)
                method_start = idx
                method_depth = depth
                for part in m_fn.group(2).split(","):
                    tokens = part.strip().split()
                    if tokens and (tokens[-1] in BAD_SHORT or tokens[-1] in BAD_PLACEHOLDERS):
                        violations.append(f"{rel}:{idx} [PL-NAME-001] short param '{tokens[-1]}' in {method_name}()")

            depth += code_part.count("{") - code_part.count("}")
            if method_name is not None and depth <= method_depth and code_part.count("}") > 0:
                if idx - method_start + 1 > 50:
                    violations.append(f"{rel}:{method_start} [PL-FN-001] {method_name}() has {idx - method_start + 1} lines (>50)")
                method_name = None

        for idx, line in enumerate(lines, 1):
            for match in re.finditer(r"\{#for\s+([a-zA-Z_][a-zA-Z0-9_]*)\s+in\b", line):
                if match.group(1) in BAD_SHORT or match.group(1) in BAD_PLACEHOLDERS:
                    violations.append(f"{rel}:{idx} [PL-NAME-001] short #for variable '{match.group(1)}'")
            if "<img " in line and "alt=" not in line:
                violations.append(f"{rel}:{idx} [PL-HTML-005] <img> missing alt attribute")
    return violations


def check_css():
    css_file = os.path.join(ROOT, "styles", "app.css")
    if not os.path.isfile(css_file):
        return []
    violations = []
    with open(css_file, "r", encoding="utf-8") as fh:
        for idx, line in enumerate(fh, 1):
            if "!important" in line and "pureline-ignore" not in line:
                violations.append(f"styles/app.css:{idx} [PL-CSS-004] unexpected !important")
    return violations


def main():
    nv_files, nvh_files, folder_counts = collect_sources()
    violations = []
    violations.extend(check_folder_density(folder_counts))
    violations.extend(check_novus_lsp(nv_files))
    violations.extend(check_nvh_files(nvh_files))
    violations.extend(check_css())

    print(f"Pureline 2.0 check: {len(nv_files)} .nv files, {len(nvh_files)} .nvh files, {len(folder_counts)} packages")
    if violations:
        for item in violations:
            print(f"  FAIL: {item}")
        sys.exit(f"Pureline check failed with {len(violations)} violation(s)")
    print("Pureline 2.0 check passed (0 violations)")


if __name__ == "__main__":
    main()
