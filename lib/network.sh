#!/usr/bin/env bash
# lib/network.sh - Modern network interface, MAC, IP, and LAN utilities (ip/iw based)

if [[ -n "${_LSCRIPT_NETWORK_SH:-}" ]]; then
    return 0
fi
_LSCRIPT_NETWORK_SH=1

net_list_interfaces() {
    local net_dir="${LSCRIPT_SYS_NET_DIR:-/sys/class/net}"
    local entry name
    [[ -d "$net_dir" ]] || return 0
    for entry in "$net_dir"/*; do
        [[ -e "$entry" ]] || continue
        name="$(basename "$entry")"
        [[ "$name" == "lo" ]] && continue
        printf '%s\n' "$name"
    done
}

net_list_wifi_interfaces() {
    local net_dir="${LSCRIPT_SYS_NET_DIR:-/sys/class/net}"
    local entry name
    [[ -d "$net_dir" ]] || return 0
    for entry in "$net_dir"/*; do
        [[ -e "$entry" ]] || continue
        name="$(basename "$entry")"
        if [[ -d "$entry/wireless" || -L "$entry/phy80211" ]]; then
            printf '%s\n' "$name"
        fi
    done
}

net_iface_exists() {
    local iface="$1"
    local net_dir="${LSCRIPT_SYS_NET_DIR:-/sys/class/net}"
    [[ -n "$iface" && -d "$net_dir/$iface" ]]
}

net_iface_state() {
    local iface="$1"
    local net_dir="${LSCRIPT_SYS_NET_DIR:-/sys/class/net}"
    if [[ -r "$net_dir/$iface/operstate" ]]; then
        tr -d '[:space:]' < "$net_dir/$iface/operstate"
    else
        printf 'unknown'
    fi
}

net_get_mac() {
    local iface="$1"
    local net_dir="${LSCRIPT_SYS_NET_DIR:-/sys/class/net}"
    if [[ -r "$net_dir/$iface/address" ]]; then
        tr -d '[:space:]' < "$net_dir/$iface/address"
        return 0
    fi
    return 1
}

net_is_valid_mac() {
    local mac="$1"
    [[ "$mac" =~ ^([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}$ ]]
}

net_is_valid_ip() {
    local ip="$1"
    # IPv4 check
    if [[ "$ip" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
        local o1 o2 o3 o4
        IFS='.' read -r o1 o2 o3 o4 <<< "$ip"
        (( 10#$o1 <= 255 && 10#$o2 <= 255 && 10#$o3 <= 255 && 10#$o4 <= 255 ))
        return $?
    fi
    # Basic IPv6 check
    [[ "$ip" == *:* && "$ip" =~ ^[0-9a-fA-F:]+$ ]]
}

net_detect_defaults() {
    local persist="${1:-true}"
    local wlan eth
    wlan="$(config_get WLAN_IFACE "")"
    eth="$(config_get ETH_IFACE "")"

    if [[ -z "$wlan" ]]; then
        wlan="$(net_list_wifi_interfaces | head -n 1 || true)"
        if [[ -n "$wlan" ]]; then
            if [[ "$persist" == "true" ]]; then
                config_set WLAN_IFACE "$wlan"
            else
                config_set_memory WLAN_IFACE "$wlan"
            fi
        fi
    fi

    if [[ -n "$wlan" && -z "$(config_get WLAN_MON_IFACE "")" ]]; then
        if [[ "$persist" == "true" ]]; then
            config_set WLAN_MON_IFACE "${wlan}mon"
        else
            config_set_memory WLAN_MON_IFACE "${wlan}mon"
        fi
    fi

    if [[ -z "$eth" ]]; then
        local iface
        while IFS= read -r iface; do
            if [[ "$iface" != "$wlan" && "$iface" != *"mon" && "$iface" != docker* && "$iface" != br-* && "$iface" != veth* ]]; then
                eth="$iface"
                break
            fi
        done < <(net_list_interfaces)
        if [[ -n "$eth" ]]; then
            if [[ "$persist" == "true" ]]; then
                config_set ETH_IFACE "$eth"
            else
                config_set_memory ETH_IFACE "$eth"
            fi
        fi
    fi
}

net_select_interface() {
    local prompt="${1:-Select interface}"
    local -a ifaces=()
    local line
    while IFS= read -r line; do
        [[ -n "$line" ]] && ifaces+=("$line")
    done < <(net_list_interfaces)

    if [[ "${#ifaces[@]}" -eq 0 ]]; then
        ui_err "No network interfaces detected."
        return 1
    fi

    local i
    for i in "${!ifaces[@]}"; do
        local st mac
        st="$(net_iface_state "${ifaces[$i]}")"
        mac="$(net_get_mac "${ifaces[$i]}" 2>/dev/null || printf 'n/a')"
        printf '  %s%d)%s %-14s (%s, %s)\n' "$C_YELLOW" "$((i + 1))" "$C_RESET" "${ifaces[$i]}" "$st" "$mac" >&2
    done

    local choice
    printf '%s%s [1-%d]: %s' "$C_YELLOW" "$prompt" "${#ifaces[@]}" "$C_RESET" >&2
    read -r choice
    if [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= ${#ifaces[@]} )); then
        printf '%s' "${ifaces[$((choice - 1))]}"
        return 0
    fi
    return 1
}

net_show_interfaces() {
    ui_header "Network Interfaces"
    if command -v ip >/dev/null 2>&1; then
        ip -brief -color addr 2>/dev/null || ip -brief addr
    else
        ui_err "'ip' command not found (install iproute2)."
        return 1
    fi
}

net_get_gateway() {
    local iface="${1:-}"
    command -v ip >/dev/null 2>&1 || return 1
    if [[ -n "$iface" ]]; then
        ip route show default dev "$iface" 2>/dev/null | awk '/default/ {print $3; exit}'
    else
        ip route show default 2>/dev/null | awk '/default/ {print $3; exit}'
    fi
}

net_local_ips_and_gateways() {
    ui_header "Local IPs & Gateways"
    if ! command -v ip >/dev/null 2>&1; then
        ui_err "'ip' command not found."
        return 1
    fi

    printf '%sInterfaces:%s\n' "$C_BOLD" "$C_RESET"
    ip -brief addr show scope global 2>/dev/null || ip -brief addr

    printf '\n%sDefault Gateways:%s\n' "$C_BOLD" "$C_RESET"
    ip route show default 2>/dev/null || ui_warn "No default gateway found."
}

net_iface_up() {
    local iface="$1"
    if ! net_iface_exists "$iface"; then
        ui_err "Interface '$iface' not found."
        return 1
    fi
    ui_info "Enabling interface $iface..."
    if run_privileged ip link set "$iface" up; then
        ui_ok "Interface $iface is UP."
    else
        ui_err "Failed to bring up $iface."
        return 1
    fi
}

net_iface_down() {
    local iface="$1"
    if ! net_iface_exists "$iface"; then
        ui_err "Interface '$iface' not found."
        return 1
    fi
    ui_info "Disabling interface $iface..."
    if run_privileged ip link set "$iface" down; then
        ui_ok "Interface $iface is DOWN."
    else
        ui_err "Failed to bring down $iface."
        return 1
    fi
}

net_view_mac() {
    ui_header "MAC Addresses"
    local iface mac state
    while IFS= read -r iface; do
        mac="$(net_get_mac "$iface" 2>/dev/null || printf 'unknown')"
        state="$(net_iface_state "$iface")"
        printf '  %-16s %s%s%s (%s)\n' "$iface" "$C_YELLOW" "$mac" "$C_RESET" "$state"
    done < <(net_list_interfaces)
}

net_change_mac() {
    ui_header "Change MAC Address"
    local iface
    iface="$(net_select_interface "Choose interface")" || return 1

    printf '\n  %s1)%s Random MAC address\n' "$C_YELLOW" "$C_RESET"
    printf '  %s2)%s Custom MAC address\n' "$C_YELLOW" "$C_RESET"
    printf '  %s0)%s Back\n' "$C_YELLOW" "$C_RESET"
    local mode
    read -r -p "Choice: " mode

    case "$mode" in
        1)
            run_privileged ip link set "$iface" down || return 1
            if command -v macchanger >/dev/null 2>&1; then
                run_privileged macchanger -r "$iface"
            else
                # Generate locally administered unicast random MAC (portable pure Bash)
                local b1 b2 b3 b4 b5 b6 rand_mac
                read -r b1 b2 b3 b4 b5 b6 < <(od -An -N6 -tx1 /dev/urandom)
                b1=$(printf '%02x' $(( (16#$b1 & 0xfe) | 0x02 )))
                rand_mac="${b1}:${b2}:${b3}:${b4}:${b5}:${b6}"
                run_privileged ip link set dev "$iface" address "$rand_mac"
            fi
            run_privileged ip link set "$iface" up
            ui_ok "New MAC for $iface: $(net_get_mac "$iface")"
            ;;
        2)
            local custom_mac
            read -r -p "Enter new MAC (e.g. 02:11:22:33:44:55): " custom_mac
            if ! net_is_valid_mac "$custom_mac"; then
                ui_err "Invalid MAC address format."
                return 1
            fi
            run_privileged ip link set "$iface" down || return 1
            run_privileged ip link set dev "$iface" address "$custom_mac"
            run_privileged ip link set "$iface" up
            ui_ok "New MAC for $iface: $(net_get_mac "$iface")"
            ;;
        *)
            return 0
            ;;
    esac
}

net_restore_mac() {
    ui_header "Restore Original MAC"
    local iface
    iface="$(net_select_interface "Choose interface")" || return 1

    if command -v macchanger >/dev/null 2>&1; then
        run_privileged ip link set "$iface" down || return 1
        run_privileged macchanger -p "$iface"
        run_privileged ip link set "$iface" up
        ui_ok "MAC restored for $iface: $(net_get_mac "$iface")"
    elif command -v ethtool >/dev/null 2>&1; then
        local perm_mac
        perm_mac="$(ethtool -P "$iface" 2>/dev/null | awk '{print $3}')"
        if net_is_valid_mac "$perm_mac"; then
            run_privileged ip link set "$iface" down || return 1
            run_privileged ip link set dev "$iface" address "$perm_mac"
            run_privileged ip link set "$iface" up
            ui_ok "Permanent MAC restored for $iface: $perm_mac"
        else
            ui_err "Could not determine permanent MAC for $iface."
            return 1
        fi
    else
        ui_warn "Install 'macchanger' or 'ethtool' to restore the permanent hardware MAC."
        return 1
    fi
}

net_public_ip() {
    ui_header "Public IP Address"
    if ! command -v curl >/dev/null 2>&1; then
        ui_err "curl is required."
        return 1
    fi

    local ip=""
    ip="$(curl -fsSL --max-time 8 https://api.ipify.org 2>/dev/null || \
          curl -fsSL --max-time 8 https://ifconfig.me/ip 2>/dev/null || true)"
    if [[ -n "$ip" ]]; then
        ui_ok "Public IP: ${C_YELLOW}${ip}${C_RESET}"
    else
        ui_err "Failed to retrieve public IP (check network connection)."
        return 1
    fi
}

net_geolocate_ip() {
    ui_header "Geolocate IP Address"
    if ! command -v curl >/dev/null 2>&1; then
        ui_err "curl is required."
        return 1
    fi

    local target_ip="${1:-}"
    if [[ -z "$target_ip" ]]; then
        read -r -p "Enter IP address (leave blank for your public IP): " target_ip
    fi

    local url="https://ipinfo.io/json"
    if [[ -n "$target_ip" ]]; then
        if ! net_is_valid_ip "$target_ip"; then
            ui_err "Invalid IP address: $target_ip"
            return 1
        fi
        url="https://ipinfo.io/${target_ip}/json"
    fi

    local body
    if ! body="$(curl -fsSL --max-time 10 "$url" 2>/dev/null)"; then
        ui_err "Lookup failed."
        return 1
    fi

    if command -v jq >/dev/null 2>&1; then
        printf '%s\n' "$body" | jq .
    elif command -v python3 >/dev/null 2>&1; then
        printf '%s\n' "$body" | python3 -m json.tool
    else
        printf '%s\n' "$body"
    fi
}

net_arp_scan() {
    ui_header "Local Network Discovery (ARP)"
    local iface="${1:-}"
    if [[ -z "$iface" ]]; then
        iface="$(net_select_interface "Choose interface to scan")" || return 1
    fi

    if command -v arp-scan >/dev/null 2>&1; then
        run_privileged arp-scan --localnet --interface="$iface"
    else
        ui_warn "arp-scan is not installed."
        if ui_confirm "Install arp-scan now?" "y"; then
            pkg_install arp-scan && run_privileged arp-scan --localnet --interface="$iface"
        else
            ui_info "Showing kernel ARP/neighbor cache instead:"
            ip neigh show dev "$iface"
        fi
    fi
}

net_open_gateway() {
    local gw
    gw="$(net_get_gateway)"
    if [[ -z "$gw" ]]; then
        ui_err "No default gateway found."
        return 1
    fi
    ui_ok "Default gateway: $gw"
    if command -v xdg-open >/dev/null 2>&1 && [[ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]]; then
        xdg-open "http://${gw}" >/dev/null 2>&1 &
        disown 2>/dev/null || true
    else
        ui_info "Gateway URL: http://${gw}"
    fi
}

net_bandwidth_monitor() {
    ui_header "Bandwidth Monitor"
    local iface
    iface="$(config_get IFTOP_IFACE "")"
    if [[ -z "$iface" ]] || ! net_iface_exists "$iface"; then
        iface="$(net_select_interface "Choose interface to monitor")" || return 1
    fi

    if command -v iftop >/dev/null 2>&1; then
        open_in_terminal "Bandwidth - $iface" sudo iftop -n -i "$iface" -b
    elif command -v nload >/dev/null 2>&1; then
        open_in_terminal "Bandwidth - $iface" nload "$iface"
    elif command -v btop >/dev/null 2>&1; then
        open_in_terminal "System & Network - btop" btop
    else
        ui_warn "Neither iftop, nload, nor btop is installed."
        if ui_confirm "Install iftop now?" "y"; then
            pkg_install iftop && open_in_terminal "Bandwidth - $iface" sudo iftop -n -i "$iface" -b
        fi
    fi
}
