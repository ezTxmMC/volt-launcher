#!/usr/bin/env bash
# Packages the unified native VoltLauncher Linux binary into .tar.gz, .deb, .rpm, and .AppImage.
#
# Usage: scripts/package-linux.sh <linux-x64|linux-arm64> <version> <binary> <out-dir>
set -euo pipefail

if [ "$#" -ne 4 ]; then
    echo "Usage: $0 <linux-x64|linux-arm64> <version> <binary> <out-dir>" >&2
    exit 1
fi

TARGET="$1"
VERSION="${2#v}"
BINARY="$(realpath "$3")"
OUT_DIR="$(mkdir -p "$4" && realpath "$4")"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

case "$TARGET" in
    linux-x64)
        DEB_ARCH="amd64"
        RPM_ARCH="x86_64"
        APPIMAGE_ARCH="x86_64"
        APPIMAGE_NAME="VoltLauncher-${VERSION}-linux-x86_64.AppImage"
        TAR_NAME="VoltLauncher-${VERSION}-linux-x86_64.tar.gz"
        DEB_NAME="VoltLauncher-${VERSION}-linux-amd64.deb"
        RPM_NAME="VoltLauncher-${VERSION}-linux-x86_64.rpm"
        ;;
    linux-arm64)
        DEB_ARCH="arm64"
        RPM_ARCH="aarch64"
        APPIMAGE_ARCH="aarch64"
        APPIMAGE_NAME="VoltLauncher-${VERSION}-linux-arm64.AppImage"
        TAR_NAME="VoltLauncher-${VERSION}-linux-arm64.tar.gz"
        DEB_NAME="VoltLauncher-${VERSION}-linux-arm64.deb"
        RPM_NAME="VoltLauncher-${VERSION}-linux-aarch64.rpm"
        ;;
    *)
        echo "package-linux.sh: unsupported target '$TARGET'" >&2
        exit 1
        ;;
esac

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# --- 1. Portable .tar.gz ------------------------------------------------------
STAGE="$WORK/VoltLauncher-${VERSION}"
mkdir -p "$STAGE"
cp "$BINARY" "$STAGE/volt-launcher"
chmod 755 "$STAGE/volt-launcher"
cp -R "$ROOT/public" "$STAGE/public"
cp -R "$ROOT/news" "$STAGE/news"
cp "$ROOT/packaging/linux/voltlauncher.desktop" "$STAGE/voltlauncher.desktop"
cp "$ROOT/packaging/linux/voltlauncher.png" "$STAGE/voltlauncher.png"
tar -C "$WORK" -czf "$OUT_DIR/$TAR_NAME" "VoltLauncher-${VERSION}"
echo "created $OUT_DIR/$TAR_NAME"

# --- 2. Debian .deb -----------------------------------------------------------
if command -v dpkg-deb >/dev/null 2>&1; then
    DEB_ROOT="$WORK/deb"
    mkdir -p "$DEB_ROOT/DEBIAN" \
             "$DEB_ROOT/opt/volt-launcher" \
             "$DEB_ROOT/usr/bin" \
             "$DEB_ROOT/usr/share/applications" \
             "$DEB_ROOT/usr/share/icons/hicolor/256x256/apps"

    cp "$BINARY" "$DEB_ROOT/opt/volt-launcher/volt-launcher"
    chmod 755 "$DEB_ROOT/opt/volt-launcher/volt-launcher"
    cp -R "$ROOT/public" "$DEB_ROOT/opt/volt-launcher/public"
    cp -R "$ROOT/news" "$DEB_ROOT/opt/volt-launcher/news"
    ln -s /opt/volt-launcher/volt-launcher "$DEB_ROOT/usr/bin/volt-launcher"
    cp "$ROOT/packaging/linux/voltlauncher.desktop" "$DEB_ROOT/usr/share/applications/voltlauncher.desktop"
    cp "$ROOT/packaging/linux/voltlauncher.png" "$DEB_ROOT/usr/share/icons/hicolor/256x256/apps/voltlauncher.png"

    DEB_VERSION="${VERSION//-/\~}"
    INSTALLED_KB="$(du -sk "$DEB_ROOT/opt" | awk '{print $1}')"
    cat > "$DEB_ROOT/DEBIAN/control" <<EOF
Package: volt-launcher
Version: ${DEB_VERSION}
Section: games
Priority: optional
Architecture: ${DEB_ARCH}
Installed-Size: ${INSTALLED_KB}
Depends: libgtk-3-0t64 | libgtk-3-0, libwebkit2gtk-4.1-0 | libwebkit2gtk-4.0-37, curl
Maintainer: VoltLauncher <https://github.com/Volt-Launcher/volt-launcher>
Description: A modern native Minecraft launcher written in Novus
 VoltLauncher is a standalone native Minecraft launcher supporting
 Microsoft accounts, Fabric, Forge, NeoForge, Quilt, and Sync Packs.
EOF
    dpkg-deb --build --root-owner-group "$DEB_ROOT" "$OUT_DIR/$DEB_NAME"
    echo "created $OUT_DIR/$DEB_NAME"
else
    echo "skipping .deb (dpkg-deb not installed)"
fi

# --- 3. RPM .rpm --------------------------------------------------------------
if command -v rpmbuild >/dev/null 2>&1; then
    RPM_TOP="$WORK/rpmbuild"
    mkdir -p "$RPM_TOP"/{BUILD,RPMS,SOURCES,SPECS,SRPMS}
    RPM_VER="${VERSION//-/\~}"
    cat > "$RPM_TOP/SPECS/volt-launcher.spec" <<EOF
Name:           volt-launcher
Version:        ${RPM_VER}
Release:        1
Summary:        A modern native Minecraft launcher written in Novus
License:        MIT
URL:            https://github.com/Volt-Launcher/volt-launcher
AutoReqProv:    no
Requires:       curl

%description
VoltLauncher is a standalone native Minecraft launcher written in Novus.

%install
mkdir -p %{buildroot}/opt/volt-launcher
mkdir -p %{buildroot}/usr/bin
mkdir -p %{buildroot}/usr/share/applications
mkdir -p %{buildroot}/usr/share/icons/hicolor/256x256/apps
install -m 755 "${BINARY}" %{buildroot}/opt/volt-launcher/volt-launcher
cp -R "${ROOT}/public" %{buildroot}/opt/volt-launcher/public
cp -R "${ROOT}/news" %{buildroot}/opt/volt-launcher/news
ln -s /opt/volt-launcher/volt-launcher %{buildroot}/usr/bin/volt-launcher
install -m 644 "${ROOT}/packaging/linux/voltlauncher.desktop" %{buildroot}/usr/share/applications/voltlauncher.desktop
install -m 644 "${ROOT}/packaging/linux/voltlauncher.png" %{buildroot}/usr/share/icons/hicolor/256x256/apps/voltlauncher.png

%files
/opt/volt-launcher
/usr/bin/volt-launcher
/usr/share/applications/voltlauncher.desktop
/usr/share/icons/hicolor/256x256/apps/voltlauncher.png
EOF
    rpmbuild --define "_topdir $RPM_TOP" --target "$RPM_ARCH" -bb "$RPM_TOP/SPECS/volt-launcher.spec"
    BUILT_RPM="$(find "$RPM_TOP/RPMS" -name '*.rpm' | head -n 1)"
    cp "$BUILT_RPM" "$OUT_DIR/$RPM_NAME"
    echo "created $OUT_DIR/$RPM_NAME"
else
    echo "skipping .rpm (rpmbuild not installed)"
fi

# --- 4. AppImage --------------------------------------------------------------
APPDIR="$WORK/VoltLauncher.AppDir"
mkdir -p "$APPDIR/usr/bin"
cp "$BINARY" "$APPDIR/usr/bin/volt-launcher"
chmod 755 "$APPDIR/usr/bin/volt-launcher"
cp -R "$ROOT/public" "$APPDIR/usr/bin/public"
cp -R "$ROOT/news" "$APPDIR/usr/bin/news"
cp "$ROOT/packaging/linux/voltlauncher.desktop" "$APPDIR/voltlauncher.desktop"
cp "$ROOT/packaging/linux/voltlauncher.png" "$APPDIR/voltlauncher.png"
ln -s voltlauncher.png "$APPDIR/.DirIcon"

cat > "$APPDIR/AppRun" <<'EOF'
#!/usr/bin/env sh
HERE="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
exec "$HERE/usr/bin/volt-launcher" "$@"
EOF
chmod 755 "$APPDIR/AppRun"

APPIMAGETOOL="${APPIMAGETOOL:-}"
if [ -z "$APPIMAGETOOL" ] && command -v appimagetool >/dev/null 2>&1; then
    APPIMAGETOOL="$(command -v appimagetool)"
fi
if [ -z "$APPIMAGETOOL" ] && [ "${SKIP_APPIMAGE:-0}" != "1" ]; then
    APPIMAGETOOL="$WORK/appimagetool"
    curl -fsSL -o "$APPIMAGETOOL" \
        "https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-${APPIMAGE_ARCH}.AppImage"
    chmod +x "$APPIMAGETOOL"
fi

if [ -n "$APPIMAGETOOL" ]; then
    ARCH="$APPIMAGE_ARCH" "$APPIMAGETOOL" --appimage-extract-and-run --no-appstream \
        "$APPDIR" "$OUT_DIR/$APPIMAGE_NAME"
    chmod +x "$OUT_DIR/$APPIMAGE_NAME"
    echo "created $OUT_DIR/$APPIMAGE_NAME"
fi
