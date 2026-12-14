# The LAZY Script (`lscript`) v3.2.0

[![CI](https://github.com/EdouardTeach/lscript/actions/workflows/ci.yml/badge.svg)](https://github.com/EdouardTeach/lscript/actions/workflows/ci.yml)
![Version](https://img.shields.io/badge/version-3.2.0-blue)
![Distros](https://img.shields.io/badge/Linux-Kali%20%7C%20Debian%20%7C%20Arch%20%7C%20Fedora%20%7C%20Bazzite-success)
![Shell](https://img.shields.io/badge/shell-Bash%20%7C%20Zsh%20%7C%20Fish-informational)

A modernized, modular, multi-distribution Linux fork of **The LAZY Script** (originally created by [Aris Melachroinos](https://github.com/arismelachroinos/lscript)), rebuilt as a **Kali Linux tools installer by category**, a dedicated **OSINT & passive reconnaissance toolkit**, and a **daily pentester productivity suite**.

> **Authorized Use Only:** This toolkit is intended strictly for network administration, educational labs, and authorized security auditing on systems and networks you own or have explicit written permission to test.

---

## Preview

```text
[*] Checking installed tools for updates...

=== Tool Updates Available (2) ===

  [brew] nmap             Homebrew formula update available (nmap)
  [pkg ] sqlmap           System package update available (sqlmap)

Update tools now? ([y] all / [s] select one by one / [N] skip):

         ██╗      █████╗ ███████╗██╗   ██╗ v3.2.0
         ██║     ██╔══██╗╚══███╔╝╚██╗ ██╔╝
         ██║     ███████║  ███╔╝  ╚████╔╝   Bazzite (rpm-ostree)
         ██║     ██╔══██║ ███╔╝    ╚██╔╝    github.com/EdouardTeach/lscript
    The  ███████╗██║  ██║███████╗   ██║  script
         ╚══════╝╚═╝  ╚═╝╚══════╝   ╚═╝   
  Workspace: lab-2026           Target: 10.10.10.5

  if) Interfaces (ip)      l) Local IPs & GW     |   scan) ARP-scan LAN
   1) Enable wlp5s0        d1) Disable wlp5s0    |  start) Start monitor mode
   2) Enable wlp5s0mon     d2) Disable wlp5s0mon |   stop) Stop monitor mode
   3) Change MAC           d3) Restore MAC       | update) Check for updates
   4) Privacy (Tor/VPN)    gate) Open gateway    | doctor) Diagnostics
   5) View public IP        6) View MACs         |     ks) Keyboard shortcuts
   7) Geolocate IP          8) Bandwidth         |      s) Settings
   9) TOOLS catalog        10) Wi-Fi auditing    |   kali) Kali installer
  11) OSINT toolkit        12) Pentester helpers |      o) Installed OS tools
  search) Search tools     ws) Workspaces        |      0) Exit
```

---

## Key Features

### 1. Dedicated OSINT & Passive Recon Section (`11` / `l --osint`)
Built-in passive workflows requiring zero extra installs (results auto-save to your active workspace's `recon/` folder):
- **Domain Recon Bundle**: DNS (`A`, `AAAA`, `NS`, `MX`, `TXT`, `_dmarc`) + WHOIS summary (`l --osint-domain example.com`).
- **Certificate Transparency (`crt.sh`)**: Passive subdomain discovery via `curl` + `jq`/`python3`.
- **HTTP Headers & Security Audit**: Checks `HSTS`, `CSP`, `X-Frame-Options`, `X-Content-Type-Options`, `Referrer-Policy`, and `Permissions-Policy`.
- **SSL/TLS Certificate & SAN Inspector**: Inspects certificate subjects, issuers, expiry dates, and SANs via `openssl`.
- **IP / ASN / Reverse DNS Intelligence**: PTR lookup, `ipinfo.io` geolocation/ASN, and network WHOIS.
- **14 dedicated OSINT modules**: `subfinder`, `amass`, `theHarvester`, `sherlock`, `holehe`, `maigret`, `spiderfoot`, `maltego`, `dnsrecon`, `fierce`, `recon-ng`, `dmitry`, `whois`, `dig`.

### 2. Daily Pentester Helpers & Engagement Workspaces (`12` / `ws`)
- **Engagement Workspaces** (`~/.local/share/lscript/workspaces/<name>/`): Creates `recon/`, `scans/`, `web/`, `loot/`, `notes/`, `screenshots/` + a structured `notes.md`, and displays the active workspace & target in the main banner.
- **Quick Nmap Scan Presets**: Fast top-1000 (`-sC -sV -T4`), Full TCP (`-p-`), Ping Sweep (`-sn`), and Vulnerability NSE (`--script vuln`), automatically saved with `-oA` into `scans/`.
- **One-Click Local HTTP File Server**: Launches `python3 -m http.server` and prints ready-to-paste `http://<IP>:<PORT>/` & `curl -O` URLs for all local and VPN (`tun0`/`wg0`) interfaces.
- **Timestamped Markdown Notes**: Append engagement findings from anywhere via `l --note "Found exposed panel on :8443"`.
- **Offline Toolbox**: Base64 encode/decode, URL encode/decode, hash format identifier (`l --hash-id`), and CIDR subnet calculator (`l --cidr`).

### 3. Kali Linux Tools Installer by Category + Per-Tool Selection (`9` / `kali`)
- **85 declarative modules** across **11 categories** in `modules/<category>/*.conf`.
- Inside **every section**, choose freely between:
  - **`m`**: Install the official **Kali metapackage** (`kali-tools-*`) on Kali Linux (or fallback to individual tools / Kali Distrobox on other distros).
  - **`i 1`** or **`i 1 3 5`**: Install one or multiple tools individually.
  - **`all`**: Install all missing tools in the section one by one via the multi-source engine.
  - **`<num>`**: Launch a tool directly (or install it on the fly if missing).
- **OS Tool Scanner (`l --scan-installed` / `o`)**: Detects all cataloged tools already installed on your OS, and auto-discovers extra `/usr/share/applications/kali-*.desktop` tools on Kali Linux (importable via `l --import-kali`).
- **Startup Update Check (`l --check-updates`)**: At every interactive launch, lists outdated installed tools (`git`, `brew`, `apt`/`pacman`/`dnf`) and prompts you to update all (`y`), pick one by one (`s`), or skip (`N`). Toggleable in **Settings (`s` → `8`)**.

### 4. Network, Wi-Fi, Privacy & Custom Shortcuts
- **Modern Linux networking (`ip` / `iw`)**: Interface toggle, monitor mode (`airmon-ng` / `iw`), random/custom/restore MAC (`macchanger` / `ip link`), local IPs & gateways, ARP LAN scan, public IP, geolocation, and bandwidth monitor (`iftop`/`nload`/`btop`).
- **Privacy menu (`4`)**: Tor `systemctl` controls, active VPN/WireGuard detection, and `proxychains4` launcher.
- **Custom Keyboard Shortcuts (`ks`)**: Save short aliases for any command and run them inside `l` or directly from your shell via `l <shortcut>`.

---

## Supported Distributions

| Distribution Family | Package Manager | Secondary Backends | Notes |
|---|---|---|---|
| **Kali / Debian / Ubuntu** | `apt` | `brew`, `pipx`, `go`, `git` | Official `kali-tools-*` metapackages & `.desktop` auto-discovery on Kali |
| **Arch / BlackArch / Manjaro** | `pacman` | `brew`, `pipx`, `go`, `git` | Automatic package name mapping (`wireshark-cli`, `proxychains-ng`, `bind`, etc.) |
| **Fedora / RHEL / Nobara** | `dnf` | `brew`, `pipx`, `go`, `git` | Automatic package name mapping (`iproute`, `bind-utils`, `perl-Image-ExifTool`, etc.) |
| **Bazzite / Silverblue / Kinoite** | `rpm-ostree` | **`brew` → `pipx` → `go` → `git`** | User-space backends prioritized automatically + built-in **Kali Distrobox** helper |

---

## Tool Categories (85 Built-in Modules)

| Category | Kali Metapackage | Included Modules |
|---|---|---|
| `osint` | `kali-tools-information-gathering` | `whois`, `dig`, `dnsrecon`, `fierce`, `theharvester`, `amass`, `subfinder`, `sherlock`, `holehe`, `maigret`, `spiderfoot`, `maltego`, `recon-ng`, `dmitry` |
| `information-gathering` | `kali-tools-information-gathering` | `nmap`, `masscan`, `rustscan`, `arp-scan`, `netdiscover`, `enum4linux-ng` |
| `vulnerability` | `kali-tools-vulnerability` | `nikto`, `nuclei`, `lynis`, `trivy`, `gvm` |
| `web` | `kali-tools-web` | `gobuster`, `ffuf`, `feroxbuster`, `dirb`, `wfuzz`, `sqlmap`, `whatweb`, `httpx`, `wpscan`, `burpsuite`, `zaproxy` |
| `passwords` | `kali-tools-passwords` | `john`, `hashcat`, `hydra`, `medusa`, `cewl`, `crunch`, `hashid`, `seclists` |
| `wireless` | `kali-tools-wireless` | `aircrack-ng`, `wifite`, `airgeddon`, `kismet`, `hcxdumptool`, `hcxtools`, `bettercap`, `reaver`, `bully`, `pixiewps` |
| `sniffing-spoofing` | `kali-tools-sniffing-spoofing` | `tcpdump`, `tshark`, `wireshark`, `mitmproxy`, `testssl`, `sslyze`, `ngrep`, `iftop`, `mtr` |
| `reverse-engineering` | `kali-tools-reverse-engineering` | `radare2`, `rizin`, `ghidra`, `gdb`, `binwalk`, `strace`, `ltrace` |
| `forensics` | `kali-tools-forensics` | `exiftool`, `sleuthkit`, `foremost`, `yara`, `autopsy` |
| `reporting` | `kali-tools-reporting` | `asciinema`, `glow`, `pandoc`, `cherrytree` |
| `utils` | *(system & privacy)* | `macchanger`, `tor`, `proxychains4`, `tmux`, `jq`, `btop` |

*(Short category aliases are accepted everywhere: `recon`, `vuln`, `wifi`, `re`, `tls`, `pass`, `report`, etc.)*

---

## Installation

```bash
git clone https://github.com/EdouardTeach/lscript.git
cd lscript
./install.sh
```

Supports **Bash**, **Zsh**, and **Fish**, with XDG-compliant user paths (`~/.config/lscript`, `~/.local/share/lscript`, `~/.local/bin/l`) and no mandatory root execution.

```bash
./install.sh --user      # Default: installs symlink to ~/.local/bin/l (no root needed)
./install.sh --system    # Installs symlink to /usr/local/bin/l (uses sudo)
./install.sh --dry-run   # Preview actions without making changes
./install.sh --yes       # Non-interactive install
```

## Quickstart & CLI Usage

```bash
# Interactive mode (checks installed tools for updates, then opens menu)
l

# Start an engagement workspace and run passive OSINT
l --workspace client-acme example.com
l --osint-domain example.com
l --note "Verified SPF/DMARC records and discovered 12 SAN hosts"

# Daily pentester CLI helpers
l --cidr 10.10.0.0/24          # Subnet range, broadcast & usable host count
l --hash-id <hash>             # Identify hash algorithm format

# Kali category & tool management
l --doctor                     # OS, backends (brew/pipx/go), loaded modules & core deps
l --scan-installed             # Show all security tools already installed on this OS
l --import-kali                # Import extra Kali OS .desktop tools into tools.d/
l --list-categories            # List all 11 categories & installed counts
l --kali-installer             # Open interactive Kali category & profile installer
l --install-metapackage web    # Install official Kali metapackage (kali-tools-web)
l --install-category web       # Install a category (metapackage or tool-by-tool)
l --install ffuf gobuster      # Install one or more specific tools
l --search tls                 # Search modules by name, category, or description
l --check-updates              # Check installed tools for updates and prompt
l --update-tools               # Update git, pipx, brew, and system tools
l <shortcut>                   # Execute a custom shortcut defined via 'ks'
```

## Adding Custom Tool Modules

Drop any `.conf` file into `~/.config/lscript/tools.d/` (or use the interactive **Add custom tool module** wizard in the Tools menu):

```ini
ID=mytool
CATEGORY=osint
BINARY=mytool
DESCRIPTION=My custom reconnaissance utility
PKG=mytool
BREW=mytool
PIPX=
GO=
GIT_REPO=
GIT_BIN=
PRIVILEGED=false
```

## Updating & Uninstalling

```bash
# Update lscript itself: inside 'l', type 'update' (or run 'git pull' in the repo)

# Uninstall
cd /path/to/lscript
./uninstall.sh          # Removes command symlink (prompts before deleting config/data)
./uninstall.sh --purge  # Also removes ~/.config/lscript, ~/.local/share/lscript, ~/.cache/lscript
```

## Development & Testing

```bash
bash -n bin/l install.sh uninstall.sh lib/*.sh tests/*.sh
shellcheck -x bin/l install.sh uninstall.sh lib/*.sh tests/*.sh
./tests/run_tests.sh
```

## Architecture

```text
lscript/
├── bin/l                      # Main entrypoint & CLI dispatcher
├── lib/
│   ├── config.sh              # XDG paths & safe config persistence
│   ├── distro.sh              # Multi-distro detection & package abstraction
│   ├── network.sh             # ip/iw interface, MAC, IP & LAN helpers
│   ├── osint.sh               # Dedicated OSINT & passive recon workflows
│   ├── pentest.sh             # Workspaces, Nmap presets, HTTP server, notes & offline toolbox
│   ├── privacy.sh             # Tor, proxychains & VPN status
│   ├── shortcuts.sh           # Custom keyboard shortcuts (ks)
│   ├── tools.sh               # Kali category/metapackage installer, OS scanner & update check
│   ├── ui.sh                  # ANSI UI, prompts & terminal auto-detection
│   ├── updater.sh             # Fork-aware git/version self-updater
│   └── wifi.sh                # Authorized wireless auditing helpers
├── modules/                   # 85 declarative tool modules across 11 categories
├── tests/run_tests.sh         # Automated syntax & unit test suite (118 checks)
├── .github/workflows/ci.yml   # GitHub Actions CI (bash -n, shellcheck, tests)
├── install.sh                 # Multi-shell installer (Bash, Zsh, Fish)
├── uninstall.sh               # Clean uninstaller
└── version.txt                # Semantic version
```

## License

See [LICENSE.md](LICENSE.md). Original project by Aris Melachroinos; v3 modernization maintained at [EdouardTeach/lscript](https://github.com/EdouardTeach/lscript).
