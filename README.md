# Geoblock

Geoblock is a lightweight Bash script and systemd service designed to block unwanted network traffic from specific countries. It utilizes the MaxMind GeoLite2 country databases, `ipset`, and `iptables` to efficiently filter and drop incoming packets based on geographic origin.

## Features

*   **Automated Blocklists:** Downloads and updates MaxMind GeoLite2 country data automatically.
*   **Efficient Filtering:** Uses `ipset` for high-performance IP matching and a custom `GEOBLOCK` chain in `iptables`.
*   **Systemd Integration:** Runs as a systemd service, ensuring protection is active on boot.
*   **Weekly Refresh & Reporting:** Includes a systemd timer that updates the blocklists weekly and can optionally send a report of blocked traffic statistics.
*   **Push Notifications:** Supports sending weekly statistics reports via [ntfy.sh](https://ntfy.sh/).
*   **Debian Package:** Easy installation and removal via a `.deb` package.

## Prerequisites

Before using Geoblock, you need a free MaxMind account to download the GeoLite2 databases.

1.  Sign up for a free MaxMind account at: [https://www.maxmind.com/en/geolite2/signup](https://www.maxmind.com/en/geolite2/signup)
2.  Generate a License Key in your MaxMind account dashboard.

The following packages are required (they will be installed automatically if you use the Debian package):
*   `bash`, `wget`, `unzip`, `ipset`, `iptables`, `coreutils`, `curl`, `gawk`, `sed`, `grep`

## Installation

The easiest way to install Geoblock is by downloading the pre-built Debian package from the [Releases](../../releases) page.

1.  Download the latest `.deb` package from the Releases page.
2.  Install the package using `dpkg` or `apt`:

```bash
sudo apt install ./geoblock_*_all.deb
```

### Manual Build

If you prefer to build the package manually from source, run the included build script on a Debian/Ubuntu system:

```bash
./build-deb.sh
```

This will create a `.deb` package in the current directory.

## Configuration

After installation, you **must** configure your MaxMind credentials.

1.  Edit the configuration file:
    ```bash
    sudo nano /etc/geoblock/geoblock.cfg
    ```
2.  Add your MaxMind Account ID and License Key:
    ```ini
    MAXMIND_ACCOUNT_ID="YOUR_ACCOUNT_ID"
    MAXMIND_LICENSE_KEY="YOUR_LICENSE_KEY"
    ```
3.  (Optional) Change the default countries to block (comma-separated ISO codes):
    ```ini
    GEO_COUNTRIES="BR,RU,CN"
    ```
4.  (Optional) Configure ntfy.sh for weekly reports:
    ```ini
    NTFY_URL="https://ntfy.sh/your_secret_topic"
    # If your topic requires authentication:
    # NTFY_TOKEN="your_access_token"
    ```

## Usage

Once configured, you can start the service to apply the blocks:

```bash
sudo systemctl start geoblock@no.service
```

The systemd timer (`geoblock.timer`) is automatically enabled during installation. It will refresh the blocklists and send reports (if configured) every Sunday at 19:00.

### CLI Commands

You can also use the `geoblock` command-line tool directly:

*   **Block specific countries (overrides config):**
    ```bash
    sudo geoblock cn,ru
    ```
*   **Unblock specific countries:**
    ```bash
    sudo geoblock --unban br
    ```
*   **Show statistics (blocked countries, IP count, traffic):**
    ```bash
    sudo geoblock --stats
    ```
*   **Reset traffic counters:**
    ```bash
    sudo geoblock --reset
    ```
*   **Send current stats to ntfy (if configured):**
    ```bash
    sudo geoblock --ntfy
    ```

## Uninstallation

To completely remove Geoblock, its configuration, and downloaded data, purge the package:

```bash
sudo apt purge geoblock
```
This will automatically stop the services, remove the `iptables` rules, flush the `ipset` lists, and delete the configuration and MaxMind data directories.

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

