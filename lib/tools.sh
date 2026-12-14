#!/usr/bin/env bash
# lib/tools.sh - Maintained multi-distro security & network tools catalog

if [[ -n "${_LSCRIPT_TOOLS_SH:-}" ]]; then
    return 0
fi
_LSCRIPT_TOOLS_SH=1

# Catalog format: id|category|binary|pkg_name|description
LSCRIPT_TOOLS_CATALOG=(
    # Network & Discovery
    "nmap|network|nmap|nmap|Network scanner and service discovery"
    "arp-scan|network|arp-scan|arp-scan|Local LAN discovery via ARP"
    "netdiscover|network|netdiscover|netdiscover|Active/passive ARP reconnaissance tool"
    "iftop|network|iftop|iftop|Real-time network bandwidth monitor"
    "tcpdump|network|tcpdump|tcpdump|CLI packet capture and analyzer"
    "tshark|network|tshark|tshark|Wireshark CLI protocol analyzer"
    "masscan|network|masscan|masscan|High-speed TCP port scanner"

    # Wi-Fi Auditing
    "aircrack-ng|wifi|aircrack-ng|aircrack-ng|Wi-Fi security auditing suite"
    "wifite|wifi|wifite|wifite|Automated wireless auditing tool"
    "airgeddon|wifi|airgeddon|airgeddon|Multi-use bash wireless auditing script"
    "kismet|wifi|kismet|kismet|Wireless detector, sniffer, and WIDS"
    "hcxdumptool|wifi|hcxdumptool|hcxdumptool|Small packet capture tool for wlan"
    "hcxtools|wifi|hcxpcapngtool|hcxtools|Conversion tools for wlan captures"
    "bettercap|wifi|bettercap|bettercap|Network, BLE, and Wi-Fi auditing framework"

    # Web & Vulnerability Assessment
    "nikto|web|nikto|nikto|Web server vulnerability scanner"
    "gobuster|web|gobuster|gobuster|Directory, DNS, and vhost discovery tool"
    "ffuf|web|ffuf|ffuf|Fast web fuzzer written in Go"
    "sqlmap|web|sqlmap|sqlmap|SQL injection detection and auditing tool"
    "whatweb|web|whatweb|whatweb|Web technology fingerprinter"
    "nuclei|web|nuclei|nuclei|Template-based vulnerability scanner"

    # OSINT & Reconnaissance
    "whois|osint|whois|whois|Domain and IP WHOIS lookup"
    "dnsrecon|osint|dnsrecon|dnsrecon|DNS enumeration tool"
    "theharvester|osint|theHarvester|theharvester|OSINT domain, email, and subdomain collector"
    "amass|osint|amass|amass|In-depth attack surface and subdomain mapping"
    "subfinder|osint|subfinder|subfinder|Passive subdomain discovery tool"

    # Password Auditing
    "john|passwords|john|john|John the Ripper password auditor"
    "hashcat|passwords|hashcat|hashcat|GPU-accelerated hash auditing tool"
    "hydra|passwords|hydra|hydra|Network login security auditor"

    # System & Privacy Utilities
    "macchanger|utils|macchanger|macchanger|MAC address viewing and spoofing utility"
    "tor|utils|tor|tor|The Onion Router privacy daemon"
    "proxychains4|utils|proxychains4|proxychains4|Force TCP connections through proxies"
    "tmux|utils|tmux|tmux|Terminal multiplexer"
    "jq|utils|jq|jq|Command-line JSON processor"
)

tools_find_entry() {
    local target_id="$1"
    local entry id
    for entry in "${LSCRIPT_TOOLS_CATALOG[@]}"; do
        id="${entry%%|*}"
        if [[ "$id" == "$target_id" ]]; then
            printf '%s' "$entry"
            return 0
        fi
    done
    return 1
}

tools_is_installed() {
    local target_id="$1"
    local entry
    entry="$(tools_find_entry "$target_id")" || return 1
    local _id _cat bin _pkg _desc
    IFS='|' read -r _id _cat bin _pkg _desc <<< "$entry"
    command -v "$bin" >/dev/null 2>&1
}

tools_install() {
    local target_id="$1"
    local entry
    if ! entry="$(tools_find_entry "$target_id")"; then
        ui_err "Unknown tool: $target_id"
        return 1
    fi

    local id _cat bin pkg desc
    IFS='|' read -r id _cat bin pkg desc <<< "$entry"

    ui_info "Installing $id ($desc)..."
    if pkg_install "$pkg"; then
        ui_ok "$id installed."
        return 0
    fi

    # Provide helpful fallback hints for Go / Git / Pipx tools not always in standard Fedora/Ubuntu repos
    case "$id" in
        ffuf|gobuster|nuclei|subfinder|amass)
            ui_warn "Package '$pkg' may not be in default repos on $DISTRO_NAME."
            ui_info "Tip: Install via Go (if installed) or Homebrew (brew install $id)."
            ;;
        airgeddon)
            ui_warn "Package 'airgeddon' may not be in default repos on $DISTRO_NAME."
            ui_info "Tip: git clone --depth 1 https://github.com/v1s1t0r1sh3r3/airgeddon.git \"$LSCRIPT_DATA_DIR/tools/airgeddon\""
            ;;
        theharvester|sqlmap)
            ui_info "Tip: You can also install via pipx (pipx install $id)."
            ;;
    esac
    return 1
}

tools_launch() {
    local target_id="$1"
    local entry
    if ! entry="$(tools_find_entry "$target_id")"; then
        ui_err "Unknown tool: $target_id"
        return 1
    fi

    local id _cat bin _pkg desc
    IFS='|' read -r id _cat bin _pkg desc <<< "$entry"

    if ! command -v "$bin" >/dev/null 2>&1; then
        ui_warn "$id is not installed."
        if ui_confirm "Install $id now?" "y"; then
            tools_install "$id" || return 1
        else
            return 1
        fi
    fi

    ui_header "$id — $desc"
    case "$id" in
        wifite|airgeddon|bettercap|kismet)
            run_privileged "$bin"
            ;;
        *)
            local args=""
            read -r -p "Arguments for '$bin' (or press Enter for --help): " args
            if [[ -z "$args" ]]; then
                "$bin" --help 2>&1 | head -n 40
            else
                local -a arg_arr=()
                read -r -a arg_arr <<< "$args"
                "$bin" "${arg_arr[@]}"
            fi
            ;;
    esac
}

tools_category_menu() {
    local category="$1"
    local title="$2"

    while true; do
        ui_clear
        ui_header "Tools — $title"

        local -a cat_ids=()
        local entry id cat bin pkg desc status_tag
        local idx=1

        for entry in "${LSCRIPT_TOOLS_CATALOG[@]}"; do
            IFS='|' read -r id cat bin pkg desc <<< "$entry"
            [[ "$cat" == "$category" ]] || continue
            cat_ids+=("$id")
            if command -v "$bin" >/dev/null 2>&1; then
                status_tag="${C_GREEN}[OK]${C_RESET}"
            else
                status_tag="${C_RED}[--]${C_RESET}"
            fi
            printf '  %s%2d)%s %-14s %s %s\n' "$C_YELLOW" "$idx" "$C_RESET" "$id" "$status_tag" "$desc"
            idx=$((idx + 1))
        done

        printf '\n  %si <num>%s Install tool   %s0)%s Back\n\n' "$C_CYAN" "$C_RESET" "$C_YELLOW" "$C_RESET"

        local choice
        read -r -p "Choose: " choice
        if [[ "$choice" == "0" || "$choice" == "q" || "$choice" == "b" || -z "$choice" ]]; then
            return 0
        elif [[ "$choice" =~ ^i[[:space:]]+([0-9]+)$ ]]; then
            local num="${BASH_REMATCH[1]}"
            if (( num >= 1 && num <= ${#cat_ids[@]} )); then
                tools_install "${cat_ids[$((num - 1))]}"
                ui_pause
            fi
        elif [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= ${#cat_ids[@]} )); then
            tools_launch "${cat_ids[$((choice - 1))]}"
            ui_pause
        else
            ui_warn "Invalid choice."
            sleep 1
        fi
    done
}

tools_menu() {
    while true; do
        ui_clear
        ui_header "Tools Catalog (${DISTRO_NAME} / ${PKG_MANAGER})"
        printf '  %s1)%s Network & Discovery\n' "$C_YELLOW" "$C_RESET"
        printf '  %s2)%s Wi-Fi Auditing\n' "$C_YELLOW" "$C_RESET"
        printf '  %s3)%s Web & Vulnerability Assessment\n' "$C_YELLOW" "$C_RESET"
        printf '  %s4)%s OSINT & Reconnaissance\n' "$C_YELLOW" "$C_RESET"
        printf '  %s5)%s Password Auditing\n' "$C_YELLOW" "$C_RESET"
        printf '  %s6)%s System & Privacy Utilities\n' "$C_YELLOW" "$C_RESET"
        printf '  %su)%s Update package cache (%s)\n' "$C_CYAN" "$C_RESET" "$PKG_MANAGER"
        printf '  %s0)%s Back\n\n' "$C_YELLOW" "$C_RESET"

        local choice
        read -r -p "Choose: " choice
        case "$choice" in
            1) tools_category_menu "network" "Network & Discovery" ;;
            2) tools_category_menu "wifi" "Wi-Fi Auditing" ;;
            3) tools_category_menu "web" "Web & Vulnerability Assessment" ;;
            4) tools_category_menu "osint" "OSINT & Reconnaissance" ;;
            5) tools_category_menu "passwords" "Password Auditing" ;;
            6) tools_category_menu "utils" "System & Privacy Utilities" ;;
            u) pkg_update_cache; ui_pause ;;
            0|q|b|"") return 0 ;;
            *) ui_warn "Invalid choice."; sleep 1 ;;
        esac
    done
}
