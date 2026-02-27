#!/bin/bash

# --- CONFIGURATION ---
INSTALL_PATH="/usr/local/bin/geoblock"
CONFIG_DIR="/etc/geoblock"
CONFIG_FILE="$CONFIG_DIR/geoblock.cfg"
SYSTEMD_DIR="/etc/systemd/system"

# Check for root privileges
if [[ $EUID -ne 0 ]]; then
   echo "Error: This script must be run as root (sudo)."
   exit 1
fi

# --- UNINSTALL LOGIC ---
if [[ "$1" == "--uninstall" ]]; then
    echo "Starting IPSET-GEOBLOCK removal..."

    # Unban countries before removal if config exists
    if [[ -f "$CONFIG_FILE" && -x "$INSTALL_PATH" ]]; then
        echo "Removing active blocks..."
        # Load countries from config 
        source "$CONFIG_FILE"
        if [[ -n "$GEO_COUNTRIES" ]]; then
            $INSTALL_PATH --unban "$GEO_COUNTRIES" 
        fi
    fi

    # Stop and disable systemd units
    echo "Stopping and disabling systemd units..."
    systemctl stop geoblock.timer 2>/dev/null
    systemctl disable geoblock.timer 2>/dev/null
    systemctl stop geoblock.service 2>/dev/null
    systemctl disable geoblock.service 2>/dev/null

    # Remove systemd files
    echo "Removing systemd files..."
    rm -f "$SYSTEMD_DIR/geoblock.service"
    rm -f "$SYSTEMD_DIR/geoblock.timer"
    systemctl daemon-reload

    # Remove binaries and configuration
    echo "Removing executable and configuration directory..."
    rm -f "$INSTALL_PATH"
    rm -rf "$CONFIG_DIR"

    echo "----------------------------------------------------------"
    echo "Removal and unblocking completed."
    echo "----------------------------------------------------------"
    exit 0
fi

# --- INSTALL LOGIC ---
echo "Starting IPSET-GEOBLOCK installation..."

# 1. Create target configuration directory
mkdir -p "$CONFIG_DIR"
echo "Directory $CONFIG_DIR created."

# 2. Deploy files from flat local directory
# Deploy main bash script
if [[ -f "./geoblock" ]]; then
    cp "./geoblock" "$INSTALL_PATH"
    chmod +x "$INSTALL_PATH"
    echo "Executable copied to $INSTALL_PATH."
else
    echo "Error: geoblock script not found in current directory."
    exit 1
fi

# Deploy configuration file
if [[ -f "./geoblock.cfg" ]]; then
    cp "./geoblock.cfg" "$CONFIG_DIR/"
    echo "Configuration file copied to $CONFIG_DIR."
else
    echo "Warning: geoblock.cfg not found."
fi

# Deploy systemd units
if [[ -f "./geoblock.service" ]]; then
    cp "./geoblock.service" "$SYSTEMD_DIR/"
    echo "Service file copied to $SYSTEMD_DIR."
else
    echo "Error: geoblock.service not found."
    exit 1
fi

if [[ -f "./geoblock.timer" ]]; then
    cp "./geoblock.timer" "$SYSTEMD_DIR/"
    echo "Timer file copied to $SYSTEMD_DIR."
else
    echo "Error: geoblock.timer not found."
    exit 1
fi

# 3. Systemd initialization
echo "Reloading systemd daemon..."
systemctl daemon-reload

echo "Enabling units..."
systemctl enable geoblock.service
systemctl enable geoblock.timer

# 4. Initial execution
echo "Starting initial geoblock service..."
systemctl start geoblock.service
systemctl start geoblock.timer

echo "----------------------------------------------------------"
echo "Installation completed."
echo "Configuration: $CONFIG_DIR/geoblock.cfg"
echo "Next report scheduled: $(systemctl list-timers geoblock.timer --no-legend | awk '{print $1, $2}')"
echo "----------------------------------------------------------"