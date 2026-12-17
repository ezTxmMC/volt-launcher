#!/usr/bin/env bash
# Installs novusc (and optionally novus-lsp with --with-lsp) into NOVUS_BIN_DIR.
# Prefers prebuilt GitHub release assets for NOVUS_VERSION and falls back to
# bootstrapping from github.com/ezTxmMC/novus when the release tag is not yet published.
set -euo pipefail

NOVUS_VERSION="${NOVUS_VERSION:-v0.1.0-pre.alpha.11}"
NOVUS_REPO="${NOVUS_REPO:-https://github.com/ezTxmMC/novus}"
NOVUS_BIN_DIR="${NOVUS_BIN_DIR:-${RUNNER_TEMP:-/tmp}/novus-bin}"
WITH_LSP=0

for arg in "$@"; do
    if [ "$arg" = "--with-lsp" ]; then
        WITH_LSP=1
    fi
done

mkdir -p "$NOVUS_BIN_DIR"

OS="$(uname -s)"
ARCH="$(uname -m)"
EXT=""
TARGET=""

case "$OS:$ARCH" in
    Linux:x86_64)            TARGET="x86_64-linux-gnu" ;;
    Linux:aarch64|Linux:arm64) TARGET="aarch64-linux-gnu" ;;
    Darwin:arm64|Darwin:aarch64) TARGET="aarch64-macos" ;;
    Darwin:x86_64)           TARGET="x86_64-macos" ;;
    MINGW*:x86_64|MSYS*:x86_64|CYGWIN*:x86_64) TARGET="x86_64-windows-gnu"; EXT=".exe" ;;
    *)
        echo "install-novus.sh: unsupported runner platform ${OS}:${ARCH}" >&2
        exit 1
        ;;
esac

NOVUSC_BIN="$NOVUS_BIN_DIR/novusc$EXT"
LSP_BIN="$NOVUS_BIN_DIR/novus-lsp$EXT"

have_all() {
    [ -x "$NOVUSC_BIN" ] || return 1
    if [ "$WITH_LSP" -eq 1 ] && [ ! -x "$LSP_BIN" ]; then
        return 1
    fi
    return 0
}

if have_all; then
    echo "Using cached novusc: $("$NOVUSC_BIN" version)"
    exit 0
fi

BASE_URL="${NOVUS_REPO}/releases/download/${NOVUS_VERSION}"
echo "Attempting prebuilt download: ${BASE_URL}/novusc-${TARGET}${EXT}"

DOWNLOAD_OK=1
if ! curl -fsSL -o "$NOVUSC_BIN" "${BASE_URL}/novusc-${TARGET}${EXT}" 2>/dev/null; then
    rm -f "$NOVUSC_BIN"
    DOWNLOAD_OK=0
fi

if [ "$DOWNLOAD_OK" -eq 1 ] && [ "$WITH_LSP" -eq 1 ]; then
    if ! curl -fsSL -o "$LSP_BIN" "${BASE_URL}/novus-lsp-${TARGET}${EXT}" 2>/dev/null; then
        rm -f "$LSP_BIN"
        DOWNLOAD_OK=0
    fi
fi

if [ "$DOWNLOAD_OK" -eq 1 ]; then
    chmod +x "$NOVUSC_BIN"
    if [ "$WITH_LSP" -eq 1 ]; then
        chmod +x "$LSP_BIN"
    fi
    echo "Installed prebuilt novusc: $("$NOVUSC_BIN" version)"
    exit 0
fi

echo "Prebuilt ${NOVUS_VERSION} not available yet; bootstrapping from ${NOVUS_REPO}.git"
SRC_DIR="$(mktemp -d "${RUNNER_TEMP:-/tmp}/novus-src.XXXXXX")"
trap 'rm -rf "$SRC_DIR"' EXIT

git clone --depth 1 "${NOVUS_REPO}.git" "$SRC_DIR"
(
    cd "$SRC_DIR"
    scripts/bootstrap.sh
    cp "build/novusc$EXT" "$NOVUSC_BIN"
    chmod +x "$NOVUSC_BIN"
    if [ "$WITH_LSP" -eq 1 ]; then
        "build/novusc$EXT" build lsp/main.nv -o "build/novus-lsp$EXT"
        cp "build/novus-lsp$EXT" "$LSP_BIN"
        chmod +x "$LSP_BIN"
    fi
)
echo "Bootstrapped novusc: $("$NOVUSC_BIN" version)"
