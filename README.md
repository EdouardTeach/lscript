# The LAZY Script (`lscript`) v3.2.0

A modernized, modular, multi-distribution Linux fork of **The LAZY Script** (originally created by [Aris Melachroinos](https://github.com/arismelachroinos/lscript)), upgraded with a **Kali Linux tools installer by category**, a dedicated **OSINT & passive recon toolkit**, and **daily pentester productivity helpers**.

> **Authorized Use Only:** This toolkit is intended strictly for network administration, educational labs, and authorized security auditing on systems and networks you own or have explicit permission to test.

## Highlights (v3.2.0)

- **Dedicated OSINT Section (`11` / `l --osint`)**: Built-in passive workflows requiring zero extra installs — Domain Recon (DNS + SPF/DMARC + WHOIS), Certificate Transparency subdomain lookup (`crt.sh`), HTTP security headers checklist, SSL/TLS certificate & SAN inspector, IP/ASN intelligence — plus 14 dedicated OSINT modules (`subfinder`, `amass`, `theHarvester`, `sherlock`, `holehe`, `maigret`, `spiderfoot`, `maltego`, etc.).
- **Pentester Daily Helpers & Workspaces (`12` / `ws`)**:
  - **Engagement Workspaces** (`~/.local/share/lscript/workspaces/<name>/`) with structured folders (`recon/`, `scans/`, `web/`, `loot/`, `notes/`, `screenshots/`) and active target displayed right in the banner.
  - **Quick Nmap Scan Presets** auto-saved (`-oA`) into the active workspace's `scans/` folder.
  - **One-click Local HTTP File Server** displaying ready-to-paste URLs for all local/VPN interfaces (`tun0`, `wg0`, LAN).
  - **Timestamped Markdown Notes** (`l --note "Found exposed admin panel on :8443"`).
  - **Offline Toolbox**: Base64 & URL encode/decode, hash format identifier (`l --hash-id`), and CIDR subnet calculator (`l --cidr`).
- **Kali Linux Category Installer (`kali-tools-*`) + Per-Tool Install**: 85 maintained tool modules across **11 categories**. Inside every section, install either the official Kali metapackage (`m`) OR individual tools (`i 1` / `i 1 3 5` / `all`).
- **OS Tool Scanner & Auto-Discovery (`l --scan-installed`)**: Detects tools already present on your OS, including `/usr/share/applications/kali-*.desktop` auto-discovery & import (`l --import-kali`) on Kali Linux.
- **Startup Tool Update Check**: On every interactive launch, lists outdated installed tools (`git`, `brew`, `apt`/`pacman`/`dnf`) and lets you approve all (`y`), pick individually (`s`), or skip (`N`). Toggleable in Settings (`s`) or runnable via `l --check-updates`.
- **Multi-distro, Non-root & XDG compliant**: Works on **Debian/Kali/Ubuntu**, **Arch/BlackArch**, and **Fedora/Bazzite/Silverblue** (with smart user-space priority for `brew`/`pipx`/`go`/`git` and a Kali Distrobox helper on immutable OS).

## Tool Categories (85 Built-in Modules)

| Category | Kali Metapackage | Examples |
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

## Installation

```bash
git clone https://github.com/EdouardTeach/lscript.git
cd lscript
./install.sh
```

```bash
./install.sh --user      # Default: installs symlink to ~/.local/bin/l (no root needed)
./install.sh --system    # Installs symlink to /usr/local/bin/l (uses sudo)
./install.sh --dry-run   # Preview actions without making changes
./install.sh --yes       # Non-interactive install
```

## Usage

```bash
l                              # Launch interactive menu (with startup tool update check)
l --doctor                     # Check OS, backends (brew/pipx/go), modules, and dependencies
l --osint                      # Open dedicated OSINT toolkit
l --osint-domain example.com   # Run passive DNS/WHOIS/DMARC recon bundle
l --workspace client-a 10.0.0.1 # Create or switch engagement workspace & active target
l --note "Open SSH on :2222"   # Append timestamped note to active workspace
l --cidr 10.10.0.0/24          # Calculate subnet range & usable hosts
l --hash-id <hash>             # Identify hash algorithm format
l --scan-installed             # Detect Kali & security tools already installed on your OS
l --import-kali                # Import extra Kali OS .desktop tools into ~/.config/lscript/tools.d
l --list-categories            # List all 11 categories & installed counts
l --kali-installer             # Open interactive Kali category & profile installer
l --install-metapackage web    # Install official Kali metapackage for a category
l --install-category web       # Install a category (metapackage or tool-by-tool)
l --install ffuf gobuster      # Install one or more specific tools
l --search <query>             # Search tool modules by name, category, or description
l --check-updates              # Show outdated installed tools and prompt to update
l --update-tools               # Update installed git, pipx, brew, and system tools
l <shortcut>                   # Run a custom shortcut defined via 'ks'
```

## Architecture

```text
lscript/
├── bin/l                      # Main entrypoint
├── lib/
│   ├── config.sh              # XDG paths & config persistence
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
├── modules/                   # 85 declarative tool modules (11 categories)
├── tests/run_tests.sh         # Automated syntax & unit tests
├── install.sh                 # Multi-shell installer
├── uninstall.sh               # Clean uninstaller
└── version.txt                # Semantic version
```

## License

See [LICENSE.md](LICENSE.md). Original project by Aris Melachroinos; v3 modernization maintained at [EdouardTeach/lscript](https://github.com/EdouardTeach/lscript).
