#!/usr/bin/env bash
# lib/privacy.sh - Modern privacy/anonymity helpers (Tor, proxychains, VPN status)

if [[ -n "${_LSCRIPT_PRIVACY_SH:-}" ]]; then
    return 0
fi
_LSCRIPT_PRIVACY_SH=1

privacy_tor_status() {
    if command -v systemctl >/dev/null 2>&1; then
        if systemctl is-active --quiet tor 2>/dev/null; then
            printf 'active'
            return 0
        fi
    fi
    if pgrep -x tor >/dev/null 2>&1; then
        printf 'active'
        return 0
    fi
    printf 'inactive'
}

privacy_vpn_interfaces() {
    local iface
    while IFS= read -r iface; do
        case "$iface" in
            wg*|tun*|tap*|tailscale*|mullvad*|proton*|nordlynx*)
                printf '%s\n' "$iface"
                ;;
        esac
    done < <(net_list_interfaces)
}

privacy_show_status() {
    ui_header "Privacy & Anonymity Status"

    local tor_st
    tor_st="$(privacy_tor_status)"
    if [[ "$tor_st" == "active" ]]; then
        ui_ok "Tor service    : ${C_GREEN}ACTIVE${C_RESET}"
    else
        ui_warn "Tor service    : ${C_RED}INACTIVE${C_RESET}"
    fi

    if command -v proxychains4 >/dev/null 2>&1; then
        ui_ok "proxychains4   : installed ($(command -v proxychains4))"
    elif command -v proxychains >/dev/null 2>&1; then
        ui_ok "proxychains    : installed ($(command -v proxychains))"
    else
        ui_warn "proxychains    : not installed"
    fi

    local vpns
    vpns="$(privacy_vpn_interfaces | tr '\n' ' ' | sed 's/ $//')"
    if [[ -n "$vpns" ]]; then
        ui_ok "VPN interfaces : ${C_GREEN}${vpns}${C_RESET}"
    else
        ui_info "VPN interfaces : none detected"
    fi
}

privacy_tor_action() {
    local action="$1"
    if ! command -v tor >/dev/null 2>&1; then
        ui_warn "Tor is not installed."
        if ui_confirm "Install tor now?" "y"; then
            pkg_install tor || return 1
        else
            return 1
        fi
    fi

    if command -v systemctl >/dev/null 2>&1; then
        ui_info "Running: systemctl $action tor"
        if run_privileged systemctl "$action" tor; then
            ui_ok "Tor $action succeeded (status: $(privacy_tor_status))."
        else
            ui_err "Failed to $action tor."
            return 1
        fi
    else
        ui_err "systemctl not found. Manage tor manually with your init system."
        return 1
    fi
}

privacy_run_via_proxychains() {
    local pc_bin=""
    if command -v proxychains4 >/dev/null 2>&1; then
        pc_bin="proxychains4"
    elif command -v proxychains >/dev/null 2>&1; then
        pc_bin="proxychains"
    else
        ui_warn "proxychains4 is not installed."
        if ui_confirm "Install proxychains4 now?" "y"; then
            pkg_install proxychains4 || return 1
            pc_bin="$(command -v proxychains4 || command -v proxychains || true)"
        else
            return 1
        fi
    fi

    if [[ "$(privacy_tor_status)" != "active" ]]; then
        ui_warn "Tor service is currently inactive; proxychains may fail if configured for Tor."
    fi

    local user_cmd
    read -r -p "Command to run through $pc_bin (e.g. curl -s https://api.ipify.org): " user_cmd
    [[ -z "$user_cmd" ]] && return 0

    local -a cmd_parts=()
    read -r -a cmd_parts <<< "$user_cmd"
    "$pc_bin" "${cmd_parts[@]}"
}

privacy_menu() {
    while true; do
        ui_clear
        privacy_show_status
        printf '\n'
        printf '  %s1)%s Start Tor service\n' "$C_YELLOW" "$C_RESET"
        printf '  %s2)%s Stop Tor service\n' "$C_YELLOW" "$C_RESET"
        printf '  %s3)%s Restart Tor service\n' "$C_YELLOW" "$C_RESET"
        printf '  %s4)%s Run a command via proxychains\n' "$C_YELLOW" "$C_RESET"
        printf '  %s5)%s Check public IP\n' "$C_YELLOW" "$C_RESET"
        printf '  %s0)%s Back\n\n' "$C_YELLOW" "$C_RESET"

        local choice
        read -r -p "Choose: " choice
        case "$choice" in
            1) privacy_tor_action start; ui_pause ;;
            2) privacy_tor_action stop; ui_pause ;;
            3) privacy_tor_action restart; ui_pause ;;
            4) privacy_run_via_proxychains; ui_pause ;;
            5) net_public_ip; ui_pause ;;
            0|q|b|"") return 0 ;;
            *) ui_warn "Invalid choice." ; sleep 1 ;;
        esac
    done
}
