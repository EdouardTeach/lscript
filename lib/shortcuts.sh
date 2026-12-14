#!/usr/bin/env bash
# lib/shortcuts.sh - Custom keyboard shortcuts (ks) manager for lscript

if [[ -n "${_LSCRIPT_SHORTCUTS_SH:-}" ]]; then
    return 0
fi
_LSCRIPT_SHORTCUTS_SH=1

declare -gA LSCRIPT_SHORTCUTS=()

# Built-in commands that cannot be overridden by custom shortcuts
shortcuts_is_reserved() {
    local name="$1"
    case "$name" in
        0|1|2|3|4|5|6|7|8|9|10|11|12|d1|d2|d3|if|l|g|gate|gateway|scan|start|stop|ks|s|tools|kali|installed|o|wifi|osint|p|pentest|ws|privacy|update|update-tools|search|doctor|help|q|exit)
            return 0
            ;;
        *)
            return 1
            ;;
    esac
}

shortcuts_load() {
    LSCRIPT_SHORTCUTS=()
    [[ -f "$LSCRIPT_SHORTCUTS_FILE" ]] || return 0

    local line alias_name cmd
    while IFS= read -r line || [[ -n "$line" ]]; do
        [[ -z "$line" || "$line" == \#* ]] && continue
        if [[ "$line" == *"|"* ]]; then
            alias_name="${line%%|*}"
            cmd="${line#*|}"
            if [[ "$alias_name" =~ ^[a-zA-Z0-9_-]+$ && -n "$cmd" ]]; then
                LSCRIPT_SHORTCUTS["$alias_name"]="$cmd"
            fi
        fi
    done < "$LSCRIPT_SHORTCUTS_FILE"
}

shortcuts_save() {
    local tmp_file alias_name
    mkdir -p "$LSCRIPT_CONFIG_DIR"
    tmp_file="${LSCRIPT_SHORTCUTS_FILE}.tmp.$$"
    {
        printf '# lscript custom shortcuts (format: alias|command)\n'
        for alias_name in "${!LSCRIPT_SHORTCUTS[@]}"; do
            printf '%s|%s\n' "$alias_name" "${LSCRIPT_SHORTCUTS[$alias_name]}"
        done | sort
    } > "$tmp_file"
    mv "$tmp_file" "$LSCRIPT_SHORTCUTS_FILE"
}

shortcuts_add() {
    local alias_name="$1"
    local cmd="$2"

    if [[ ! "$alias_name" =~ ^[a-zA-Z0-9_-]+$ ]]; then
        ui_err "Shortcut name must contain only letters, digits, '-' or '_'."
        return 1
    fi

    if shortcuts_is_reserved "$alias_name"; then
        ui_err "'$alias_name' is a reserved lscript command."
        return 1
    fi

    if [[ -z "$cmd" ]]; then
        ui_err "Command cannot be empty."
        return 1
    fi

    shortcuts_load
    LSCRIPT_SHORTCUTS["$alias_name"]="$cmd"
    shortcuts_save
    ui_ok "Shortcut saved: ${C_YELLOW}${alias_name}${C_RESET} -> ${cmd}"
}

shortcuts_remove() {
    local alias_name="$1"
    shortcuts_load
    if [[ -z "${LSCRIPT_SHORTCUTS[$alias_name]+x}" ]]; then
        ui_err "Shortcut '$alias_name' does not exist."
        return 1
    fi
    unset 'LSCRIPT_SHORTCUTS[$alias_name]'
    shortcuts_save
    ui_ok "Shortcut '$alias_name' removed."
}

shortcuts_resolve() {
    local alias_name="$1"
    shortcuts_load
    if [[ -n "${LSCRIPT_SHORTCUTS[$alias_name]+x}" ]]; then
        printf '%s' "${LSCRIPT_SHORTCUTS[$alias_name]}"
        return 0
    fi
    return 1
}

shortcuts_list() {
    shortcuts_load
    if [[ "${#LSCRIPT_SHORTCUTS[@]}" -eq 0 ]]; then
        ui_info "No custom shortcuts defined yet."
        return 0
    fi

    local alias_name
    for alias_name in $(printf '%s\n' "${!LSCRIPT_SHORTCUTS[@]}" | sort); do
        printf '  %s%-16s%s -> %s\n' "$C_YELLOW" "$alias_name" "$C_RESET" "${LSCRIPT_SHORTCUTS[$alias_name]}"
    done
}

shortcuts_run() {
    local alias_name="$1"
    local cmd
    if ! cmd="$(shortcuts_resolve "$alias_name")"; then
        return 1
    fi
    ui_info "Running shortcut '$alias_name': $cmd"
    bash -c "$cmd"
}

shortcuts_menu() {
    while true; do
        ui_clear
        ui_header "Keyboard Shortcuts (ks)"
        shortcuts_list
        printf '\n'
        printf '  %s1)%s Add or update a shortcut\n' "$C_YELLOW" "$C_RESET"
        printf '  %s2)%s Remove a shortcut\n' "$C_YELLOW" "$C_RESET"
        printf '  %s0)%s Back\n\n' "$C_YELLOW" "$C_RESET"

        local choice
        read -r -p "Choose: " choice
        case "$choice" in
            1)
                local alias_name cmd
                read -r -p "Shortcut name (e.g. nm, myscan): " alias_name
                read -r -p "Command to run (e.g. nmap -sV 192.168.1.1): " cmd
                shortcuts_add "$alias_name" "$cmd"
                ui_pause
                ;;
            2)
                local rm_alias
                read -r -p "Shortcut name to remove: " rm_alias
                shortcuts_remove "$rm_alias"
                ui_pause
                ;;
            0|q|b|"") return 0 ;;
            *) ui_warn "Invalid choice."; sleep 1 ;;
        esac
    done
}
