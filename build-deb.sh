#!/bin/bash

# --- Configuration ---
PKG_NAME="geoblock"
VERSION="${VERSION:-0.0.0-dev}"
ARCH="all"
BUILD_ROOT="build"
BUILD_DIR="${BUILD_ROOT}/${PKG_NAME}_${VERSION}_${ARCH}"

echo "🔨 Building Debian package: ${PKG_NAME}_${VERSION}_${ARCH}.deb..."

# 1. Clean up old build directory
rm -rf "$BUILD_ROOT"
mkdir -p "$BUILD_DIR"

# 2. Create the target directory structure
mkdir -p "${BUILD_DIR}/usr/local/bin"
mkdir -p "${BUILD_DIR}/etc/geoblock"
mkdir -p "${BUILD_DIR}/lib/systemd/system" # Packages usually put systemd units in /lib instead of /etc
mkdir -p "${BUILD_DIR}/usr/share/doc/${PKG_NAME}"
mkdir -p "${BUILD_DIR}/DEBIAN"

# 3. Copy project files to their target locations
cp geoblock "${BUILD_DIR}/usr/local/bin/"
sed -i "s/__VERSION__/${VERSION}/g" "${BUILD_DIR}/usr/local/bin/geoblock"
chmod 755 "${BUILD_DIR}/usr/local/bin/geoblock"

cp geoblock.cfg.example "${BUILD_DIR}/etc/geoblock/"
chmod 644 "${BUILD_DIR}/etc/geoblock/geoblock.cfg.example"

cp geoblock@.service "${BUILD_DIR}/lib/systemd/system/"
cp geoblock.timer "${BUILD_DIR}/lib/systemd/system/"
chmod 644 "${BUILD_DIR}/lib/systemd/system/geoblock"*

if [ -f "LICENSE.md" ]; then
    cp LICENSE.md "${BUILD_DIR}/usr/share/doc/${PKG_NAME}/copyright"
elif [ -f "LICENSE" ]; then
    cp LICENSE "${BUILD_DIR}/usr/share/doc/${PKG_NAME}/copyright"
fi
chmod 644 "${BUILD_DIR}/usr/share/doc/${PKG_NAME}/copyright" 2>/dev/null || true

# 4. Create DEBIAN/control file
cat <<EOF > "${BUILD_DIR}/DEBIAN/control"
Package: ${PKG_NAME}
Version: ${VERSION}
Architecture: ${ARCH}
Maintainer: Tobias Kneidl <tobias@kneidl-home.de>
Depends: bash, wget, unzip, ipset, iptables, coreutils, curl, gawk, sed, grep
Description: Geoblocking tool using ipset, iptables, and ip6tables
 Downloads MaxMind GeoLite2 country data, creates dual-stack ipsets (IPv4/IPv6),
 and manages firewall rules via a custom GEOBLOCK chain to block traffic from specific countries.
EOF

# 5. Create DEBIAN/postinst (Runs AFTER the files are copied)
cat <<'EOF' > "${BUILD_DIR}/DEBIAN/postinst"
#!/bin/bash
set -e

CONFIG_DIR="/etc/geoblock"
CONFIG_FILE="$CONFIG_DIR/geoblock.cfg"
EXAMPLE_FILE="$CONFIG_DIR/geoblock.cfg.example"

# Setup initial config if it doesn't exist yet
if [ ! -f "$CONFIG_FILE" ]; then
    cp "$EXAMPLE_FILE" "$CONFIG_FILE"
    echo "✅ Default configuration created at $CONFIG_FILE"
fi

# set permissions and ownership for config file
chown root:root "$CONFIG_FILE"
chmod 600 "$CONFIG_FILE"

# Reload systemd to pick up the new units
systemctl daemon-reload

# Enable the timer and the default 'no' service instance
systemctl enable geoblock.timer || true
systemctl start geoblock.timer || true
systemctl enable geoblock@no.service || true

echo "----------------------------------------------------------"
echo "✅ geoblock installation complete."
echo "⚠️  ACTION REQUIRED: Edit $CONFIG_FILE to add your MaxMind credentials!"
echo "   Then run manually once: systemctl start geoblock@no.service"
echo "----------------------------------------------------------"

exit 0
EOF
chmod 755 "${BUILD_DIR}/DEBIAN/postinst"

# 6. Create DEBIAN/prerm (Runs BEFORE the files are deleted)
cat <<'EOF' > "${BUILD_DIR}/DEBIAN/prerm"
#!/bin/bash
set -e

# Stop services and remove blocks before uninstalling
if [ "$1" = "remove" ]; then
    echo "🛑 Stopping services and removing active blocks..."
    systemctl stop geoblock.timer || true
    systemctl disable geoblock.timer || true
    systemctl stop "geoblock@*.service" || true
    systemctl disable "geoblock@no.service" || true
    systemctl disable "geoblock@yes.service" || true
    
    # Unban everything to clean up iptables and ipsets
    if [ -x "/usr/local/bin/geoblock" ]; then
        /usr/local/bin/geoblock --unban || true
    fi
fi

exit 0
EOF
chmod 755 "${BUILD_DIR}/DEBIAN/prerm"

# 7. Create DEBIAN/postrm (Runs AFTER the files are deleted)
cat <<'EOF' > "${BUILD_DIR}/DEBIAN/postrm"
#!/bin/bash
set -e

# Only run this on complete purge, not on standard remove
if [ "$1" = "purge" ]; then
    echo "🗑️ Purging configuration and data..."
    rm -rf /etc/geoblock
    rm -rf /var/lib/GeoIP/GeoLite2-Country-CSV_*
    rm -f /var/lib/GeoIP/maxmind.zip
    # Only remove GeoIP dir if empty
    rmdir --ignore-fail-on-non-empty /var/lib/GeoIP || true
fi

systemctl daemon-reload || true

exit 0
EOF
chmod 755 "${BUILD_DIR}/DEBIAN/postrm"

# 8. Build the package
if command -v dpkg-deb >/dev/null 2>&1; then
    # Fix for WSL/Windows mounts: build on Linux native /tmp filesystem
    TMP_BUILD_DIR="/tmp/${PKG_NAME}_build"
    rm -rf "$TMP_BUILD_DIR"
    mkdir -p "$TMP_BUILD_DIR"
    cp -r "$BUILD_ROOT"/* "$TMP_BUILD_DIR/"
    
    # Enforce correct permissions for the DEBIAN directory natively
    chmod 755 "$TMP_BUILD_DIR/${PKG_NAME}_${VERSION}_${ARCH}/DEBIAN"
    chmod 755 "$TMP_BUILD_DIR/${PKG_NAME}_${VERSION}_${ARCH}/DEBIAN/"* 2>/dev/null || true
    chmod 644 "$TMP_BUILD_DIR/${PKG_NAME}_${VERSION}_${ARCH}/DEBIAN/control"
    
    dpkg-deb --build "$TMP_BUILD_DIR/${PKG_NAME}_${VERSION}_${ARCH}"
    mv "$TMP_BUILD_DIR"/*.deb .
    rm -rf "$TMP_BUILD_DIR"
    
    echo "🎉 Package created successfully: $(ls *.deb | head -n 1)"
else
    echo "⚠️  'dpkg-deb' command not found! Cannot build the .deb file here."
    echo "    The build structure is ready in the '${BUILD_DIR}' directory."
    echo "    Run this script on a Debian/Ubuntu system (or inside WSL) to create the package."
fi
