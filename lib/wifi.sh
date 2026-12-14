#!/usr/bin/env bash
# lib/wifi.sh - Authorized wireless auditing helpers (iw / aircrack-ng / wifite / airgeddon)

if [[ -n "${_LSCRIPT_WIFI_SH:-}" ]]; then
    return 0
fi
_LSCRIPT_WIFI_SH=1

wifi_select_interface() {
    local -a wifis=()
    local line
    while IFS= read -r line; do
        [[ -n "$line" ]] && wifis+=("$line")
    done < <(net_list_wifi_interfaces)

    if [[ "${#wifis[@]}" -eq 0 ]]; then
        ui_err "No wireless interfaces detected."
        return 1
    fi

    if [[ "${#wifis[@]}" -eq 1 ]]; then
        printf '%s' "${wifis[0]}"
        return 0
    fi

    local i
    for i in "${!wifis[@]}"; do
        printf '  %s%d)%s %s (%s)\n' "$C_YELLOW" "$((i + 1))" "$C_RESET" "${wifis[$i]}" "$(net_iface_state "${wifis[$i]}")" >&2
    done

    local choice
    printf '%sSelect wireless interface [1-%d]: %s' "$C_YELLOW" "${#wifis[@]}" "$C_RESET" >&2
    read -r choice
    if [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= ${#wifis[@]} )); then
        printf '%s' "${wifis[$((choice - 1))]}"
        return 0
    fi
    return 1
}

wifi_start_monitor() {
    ui_header "Start Monitor Mode"
    local iface="${1:-$(config_get WLAN_IFACE "")}"
    if [[ -z "$iface" ]] || ! net_iface_exists "$iface"; then
        iface="$(wifi_select_interface)" || return 1
    fi

    if command -v airmon-ng >/dev/null 2>&1; then
        if ui_confirm "Stop interfering processes (airmon-ng check kill)?" "n"; then
            run_privileged airmon-ng check kill
        fi
        run_privileged airmon-ng start "$iface"
        if net_iface_exists "${iface}mon"; then
            config_set WLAN_MON_IFACE "${iface}mon"
            ui_ok "Monitor interface active: ${iface}mon"
        else
            config_set WLAN_MON_IFACE "$iface"
            ui_ok "Monitor mode enabled on: $iface"
        fi
    elif command -v iw >/dev/null 2>&1; then
        run_privileged ip link set "$iface" down || return 1
        if run_privileged iw dev "$iface" set type monitor; then
            run_privileged ip link set "$iface" up
            config_set WLAN_MON_IFACE "$iface"
            ui_ok "Monitor mode enabled on $iface (via iw)."
        else
            run_privileged ip link set "$iface" up
            ui_err "Driver/interface $iface refused monitor mode."
            return 1
        fi
    else
        ui_err "Install 'aircrack-ng' or 'iw' to manage monitor mode."
        return 1
    fi
}

wifi_stop_monitor() {
    ui_header "Stop Monitor Mode"
    local mon_iface="${1:-$(config_get WLAN_MON_IFACE "")}"
    if [[ -z "$mon_iface" ]] || ! net_iface_exists "$mon_iface"; then
        mon_iface="$(wifi_select_interface)" || return 1
    fi

    if command -v airmon-ng >/dev/null 2>&1; then
        run_privileged airmon-ng stop "$mon_iface"
    elif command -v iw >/dev/null 2>&1; then
        run_privileged ip link set "$mon_iface" down || return 1
        run_privileged iw dev "$mon_iface" set type managed
        run_privileged ip link set "$mon_iface" up
    else
        ui_err "Install 'aircrack-ng' or 'iw' to stop monitor mode."
        return 1
    fi

    if command -v systemctl >/dev/null 2>&1 && systemctl list-unit-files NetworkManager.service >/dev/null 2>&1; then
        if ui_confirm "Restart NetworkManager?" "y"; then
            run_privileged systemctl restart NetworkManager
        fi
    fi
    ui_ok "Monitor mode stopped."
}

wifi_scan_networks() {
    ui_header "Scan Nearby Wi-Fi Networks"
    local iface
    iface="$(wifi_select_interface)" || return 1

    if command -v airodump-ng >/dev/null 2>&1 && [[ "$(iw dev "$iface" info 2>/dev/null | awk '/type/ {print $2}')" == "monitor" ]]; then
        open_in_terminal "airodump-ng - $iface" sudo airodump-ng "$iface"
    elif command -v nmcli >/dev/null 2>&1; then
        nmcli device wifi list ifname "$iface"
    elif command -v iw >/dev/null 2>&1; then
        run_privileged iw dev "$iface" scan | grep -E '^(BSS|	SSID:|	signal:|	freq:)' | head -n 80
    else
        ui_err "Install 'nmcli', 'iw', or 'aircrack-ng' to scan Wi-Fi networks."
        return 1
    fi
}

wifi_handshake_helper() {
    ui_header "WPA/WPA2 Handshake Capture & Audit"
    ui_warn "Authorized testing only: run exclusively on networks you own or have explicit permission to audit."
    printf '\n'
    printf '  %s1)%s Capture with airodump-ng (monitor interface)\n' "$C_YELLOW" "$C_RESET"
    printf '  %s2)%s Audit captured handshake with aircrack-ng\n' "$C_YELLOW" "$C_RESET"
    printf '  %s3)%s List saved handshakes (%s)\n' "$C_YELLOW" "$C_RESET" "$LSCRIPT_HANDSHAKES_DIR"
    printf '  %s0)%s Back\n\n' "$C_YELLOW" "$C_RESET"

    local choice
    read -r -p "Choose: " choice
    case "$choice" in
        1)
            if ! command -v airodump-ng >/dev/null 2>&1; then
                ui_warn "aircrack-ng is not installed."
                ui_confirm "Install aircrack-ng?" "y" && pkg_install aircrack-ng || return 1
            fi
            local mon_iface bssid channel prefix
            mon_iface="$(config_get WLAN_MON_IFACE "")"
            read -r -p "Monitor interface [${mon_iface}]: " input_iface
            mon_iface="${input_iface:-$mon_iface}"
            read -r -p "Target BSSID (optional, blank for all): " bssid
            read -r -p "Channel (optional, blank for hopping): " channel
            prefix="$LSCRIPT_HANDSHAKES_DIR/capture_$(date +%Y%m%d_%H%M%S)"

            local -a cmd=(sudo airodump-ng -w "$prefix")
            [[ -n "$bssid" ]] && cmd+=(--bssid "$bssid")
            [[ -n "$channel" ]] && cmd+=(-c "$channel")
            cmd+=("$mon_iface")
            open_in_terminal "airodump-ng capture" "${cmd[@]}"
            ui_ok "Capture output prefix: $prefix"
            ;;
        2)
            if ! command -v aircrack-ng >/dev/null 2>&1; then
                ui_err "aircrack-ng is not installed."
                return 1
            fi
            local cap_file wordlist
            read -r -p "Path to .cap/.pcap file: " cap_file
            read -r -p "Path to wordlist: " wordlist
            if [[ ! -f "$cap_file" || ! -f "$wordlist" ]]; then
                ui_err "Capture file or wordlist not found."
                return 1
            fi
            aircrack-ng -w "$wordlist" "$cap_file"
            ;;
        3)
            ls -lh "$LSCRIPT_HANDSHAKES_DIR"
            ;;
        *)
            return 0
            ;;
    esac
}

wifi_menu() {
    while true; do
        ui_clear
        ui_header "Wi-Fi Auditing Menu"
        printf '  Configured WLAN    : %s%s%s\n' "$C_YELLOW" "$(config_get WLAN_IFACE "unset")" "$C_RESET"
        printf '  Monitor Interface  : %s%s%s\n' "$C_YELLOW" "$(config_get WLAN_MON_IFACE "unset")" "$C_RESET"
        printf '  Handshakes folder  : %s\n\n' "$LSCRIPT_HANDSHAKES_DIR"

        printf '  %s1)%s Start monitor mode\n' "$C_YELLOW" "$C_RESET"
        printf '  %s2)%s Stop monitor mode\n' "$C_YELLOW" "$C_RESET"
        printf '  %s3)%s Scan nearby Wi-Fi networks\n' "$C_YELLOW" "$C_RESET"
        printf '  %s4)%s Handshake capture & audit (aircrack-ng)\n' "$C_YELLOW" "$C_RESET"
        printf '  %s5)%s Launch wifite\n' "$C_YELLOW" "$C_RESET"
        printf '  %s6)%s Launch airgeddon\n' "$C_YELLOW" "$C_RESET"
        printf '  %s0)%s Back\n\n' "$C_YELLOW" "$C_RESET"

        local choice
        read -r -p "Choose: " choice
        case "$choice" in
            1) wifi_start_monitor; ui_pause ;;
            2) wifi_stop_monitor; ui_pause ;;
            3) wifi_scan_networks; ui_pause ;;
            4) wifi_handshake_helper; ui_pause ;;
            5) tools_launch "wifite"; ui_pause ;;
            6) tools_launch "airgeddon"; ui_pause ;;
            0|q|b|"") return 0 ;;
            *) ui_warn "Invalid choice."; sleep 1 ;;
        esac
    done
}
