#!/bin/bash

# --- CONFIGURATION ---
INSTALL_PATH="/usr/local/bin/geoblock"
CONFIG_DIR="/etc/geoblock"
CONFIG_FILE="$CONFIG_DIR/geoblock.cfg"
SYSTEMD_DIR="/etc/systemd/system"
MAXMIND_DIR="/var/lib/GeoIP"

# --- COLORS ---
YELLOW='\033[1;33m'
NC='\033[0m' # No Color (Reset)

# Check for root privileges
if [[ $EUID -ne 0 ]]; then
   echo "❌ Error: This script must be run as root (sudo)."
   exit 1
fi

# --- UNINSTALL LOGIC ---
if [[ "$1" == "--uninstall" ]]; then
    echo "🗑️ Starting geoblock removal..."

    if [[ -x "$INSTALL_PATH" ]]; then
        echo "🔓 Removing all active blocks (auto-detection)..."
        $INSTALL_PATH --unban
    fi

    echo "🛑 Stopping and disabling systemd units..."
    # Disable and stop the timer first
    systemctl stop geoblock.timer 2>/dev/null
    systemctl disable geoblock.timer 2>/dev/null

    # Disable and stop all possible instances of the template
    systemctl stop "geoblock@*.service" 2>/dev/null
    systemctl disable "geoblock@no.service" 2>/dev/null
    systemctl disable "geoblock@yes.service" 2>/dev/null

    echo "🚚 Removing system files..."
    rm -f "$INSTALL_PATH"
    rm -f "$SYSTEMD_DIR/geoblock@.service"
    rm -f "$SYSTEMD_DIR/geoblock.timer"
    systemctl daemon-reload

    # Optional data removal
    echo ""
    read -p "❓ Do you want to remove the configuration and GeoIP data as well? (y/N): " confirm
    if [[ "$confirm" == [yY] ]]; then
        echo "🗑️ Removing configuration and MaxMind data..."
        rm -rf "$CONFIG_DIR"
        rm -rf "$MAXMIND_DIR"
        echo "✅ All directories removed."
    fi

    echo "✅ Uninstallation completed."
    exit 0
fi

# --- INSTALLATION LOGIC ---

# 1. Check and install dependencies
echo "📦 Checking dependencies..."
apt-get update -qq
apt-get install -y wget unzip ipset iptables coreutils

# 2. Setup directories
echo "📁 Creating directories..."
mkdir -p "$CONFIG_DIR"
mkdir -p "$MAXMIND_DIR"

# 3. Deploy main bash script
if [[ -f "./geoblock" ]]; then
    cp "./geoblock" "$INSTALL_PATH"
    chmod +x "$INSTALL_PATH"
    echo "✅ Executable installed to $INSTALL_PATH."
else
    echo "❌ Error: geoblock script not found in current directory."
    exit 1
fi

# 4. Deploy configuration file
if [[ ! -f "$CONFIG_FILE" ]]; then
    if [[ -f "./geoblock.cfg" ]]; then
        cp "./geoblock.cfg" "$CONFIG_FILE"
        echo "✅ Configuration created from local geoblock.cfg"
    elif [[ -f "./geoblock.cfg.example" ]]; then
        cp "./geoblock.cfg.example" "$CONFIG_FILE"
        echo "✅ Configuration created from geoblock.cfg.example"
    else
        echo "⚠️  Warning: No configuration template found!"
    fi
else
    echo "ℹ️  Configuration file already exists. Preservation mode active."
fi

# 5. Deploy systemd units
for unit in "geoblock@.service" "geoblock.timer"; do
    if [[ -f "./$unit" ]]; then
        cp "./$unit" "$SYSTEMD_DIR/"
        echo "✅ Systemd unit $unit deployed."
    else
        echo "❌ Error: $unit not found."
        exit 1
    fi
done

# 6. Systemd initialization
echo "🔄 Reloading systemd daemon..."
systemctl daemon-reload
systemctl enable geoblock.timer
systemctl start geoblock.timer
systemctl enable geoblock@no.service

echo "✅ Systemd units enabled and timer started."

# 7. Initial execution check
source "$CONFIG_FILE"
if [[ "$MAXMIND_ACCOUNT_ID" != "YOUR_ID_HERE" && -n "$MAXMIND_ACCOUNT_ID" ]]; then
    echo "🚀 Starting initial geoblock run..."
    systemctl start geoblock@no.service
    echo "✅ Initial run triggered successfully."
else
    echo -e "${YELLOW}----------------------------------------------------------${NC}"
    echo -e "${YELLOW}ℹ️  ATTENTION: ACTION REQUIRED${NC}"
    echo -e "${YELLOW}1. Please configure your MaxMind keys in:${NC}"
    echo -e "   $CONFIG_FILE"
    echo -e ""
    echo -e "${YELLOW}2. After configuration, start the service manually with:${NC}"
    echo -e "   systemctl start geoblock@no.service"
    echo -e "${YELLOW}----------------------------------------------------------${NC}"
fi

echo "----------------------------------------------------------"
echo "✅ Installation completed successfully!"
echo "📍 Configuration: $CONFIG_FILE"
echo "📍 Data directory: $MAXMIND_DIR"
echo "----------------------------------------------------------"