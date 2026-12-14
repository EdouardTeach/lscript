# The LAZY Script (`lscript`) v3.0.0

A modernized, modular, multi-distribution Linux fork of **The LAZY Script** (originally created by [Aris Melachroinos](https://github.com/arismelachroinos/lscript)).

> **Authorized Use Only:** This toolkit is intended strictly for network administration, educational labs, and authorized security auditing on systems and networks you own or have explicit permission to test.

## What's New in v3.0.0

- **Multi-distribution support**: Automatic detection and package mapping for **Debian / Kali / Ubuntu** (`apt`), **Arch / BlackArch** (`pacman`), and **Fedora / Bazzite / Silverblue** (`dnf` / `rpm-ostree`).
- **Non-root & XDG compliant**: No more hardcoded `/root/lscript` or `/bin/lscript`. Runs as a regular user with `sudo` invoked only when needed; stores config/data in `~/.config/lscript` and `~/.local/share/lscript`.
- **Modern Linux tooling**: Migrated from deprecated `ifconfig` / `iwconfig` / Python 2 to `ip`, `iw`, `curl`, and standard distro packages.
- **Bash, Zsh & Fish support**: Idempotent user (`~/.local/bin/l`) or system (`/usr/local/bin/l`) installation.
- **Generic terminal detection**: Automatically detects `$TERMINAL`, `ptyxis`, `qterminal`, `xfce4-terminal`, `gnome-terminal`, `konsole`, `alacritty`, `kitty`, `wezterm`, `foot`, `xterm` (or runs inline in headless/SSH sessions).
- **Modular architecture**: Replaced the legacy ~14,000-line monolith with clean, tested modules under `lib/`.
- **Curated, maintained tool catalog**: Removed dead 2017–2020 Python 2 repos and high-risk/obsolete scripts in favor of maintained, standard security and networking utilities.
- **CLI shortcuts & diagnostics**: Run `l --doctor` for environment checks or `l <shortcut>` to execute custom shortcuts directly from the command line.

## Features

- **Network management**: View interfaces (`ip`), local IPs & gateways, open default gateway, enable/disable interfaces, change/restore MAC address, view public IP, IP geolocation, local ARP scan, bandwidth monitor.
- **Privacy & Anonymity**: Manage Tor service (`systemctl`), check active VPN/WireGuard interfaces, run commands via `proxychains4`.
- **Wi-Fi auditing**: Start/stop monitor mode (`airmon-ng` / `iw`), scan nearby APs, WPA/WPA2 handshake capture & audit helpers, quick launchers for `wifite` and `airgeddon`.
- **Curated Tools Catalog**: Categorized installer & launcher for Network (`nmap`, `arp-scan`, `netdiscover`, `iftop`, `tcpdump`, `tshark`, `masscan`), Wi-Fi (`aircrack-ng`, `wifite`, `airgeddon`, `kismet`, `hcxdumptool`, `hcxtools`, `bettercap`), Web (`nikto`, `gobuster`, `ffuf`, `sqlmap`, `whatweb`, `nuclei`), OSINT (`whois`, `dnsrecon`, `theHarvester`, `amass`, `subfinder`), Passwords (`john`, `hashcat`, `hydra`), and Utilities (`macchanger`, `tor`, `proxychains4`, `tmux`, `jq`).
- **Custom Keyboard Shortcuts (`ks`)**: Define short aliases for any command and invoke them either inside `l` or directly via `l <alias>`.

## Installation

```bash
git clone https://github.com/EdouardTeach/lscript.git
cd lscript
./install.sh
```

### Installer options

```bash
./install.sh --user      # Default: installs symlink to ~/.local/bin/l (no root needed)
./install.sh --system    # Installs symlink to /usr/local/bin/l (uses sudo)
./install.sh --dry-run   # Preview actions without making changes
./install.sh --yes       # Non-interactive install
```

## Usage

```bash
l              # Launch interactive menu
l --doctor     # Check OS, package manager, terminal, and core dependencies
l --version    # Show version
l --help       # Show CLI help
l <shortcut>   # Run a custom shortcut defined via 'ks'
```

## Updating

Inside `l`, type `update` (or run `git pull` inside the cloned directory).

## Uninstalling

```bash
cd /path/to/lscript
./uninstall.sh          # Removes command symlink (prompts before deleting config/data)
./uninstall.sh --purge  # Also deletes ~/.config/lscript, ~/.local/share/lscript, ~/.cache/lscript
```

## Development & Testing

```bash
./tests/run_tests.sh
```

## Architecture

```text
lscript/
├── bin/l              # Main entrypoint
├── lib/
│   ├── config.sh      # XDG paths & config persistence
│   ├── distro.sh      # Multi-distro detection & package abstraction
│   ├── network.sh     # ip/iw interface, MAC, IP & LAN helpers
│   ├── privacy.sh     # Tor, proxychains & VPN status
│   ├── shortcuts.sh   # Custom keyboard shortcuts (ks)
│   ├── tools.sh       # Curated multi-distro tools catalog
│   ├── ui.sh          # ANSI UI, prompts & terminal auto-detection
│   ├── updater.sh     # Fork-aware git/version self-updater
│   └── wifi.sh        # Authorized wireless auditing helpers
├── tests/run_tests.sh # Automated syntax & unit tests
├── install.sh         # Multi-shell installer
├── uninstall.sh       # Clean uninstaller
└── version.txt        # Semantic version
```

## License

See [LICENSE.md](LICENSE.md). Original project by Aris Melachroinos; v3 modernization maintained at [EdouardTeach/lscript](https://github.com/EdouardTeach/lscript).
