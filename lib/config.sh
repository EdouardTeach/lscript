#!/usr/bin/env bash
# lib/config.sh - Configuration and XDG path management for lscript

# Guard against double-sourcing
if [[ -n "${_LSCRIPT_CONFIG_SH:-}" ]]; then
    return 0
fi
_LSCRIPT_CONFIG_SH=1

LSCRIPT_REPO="${LSCRIPT_REPO:-EdouardTeach/lscript}"
LSCRIPT_BRANCH="${LSCRIPT_BRANCH:-master}"

# Determine LSCRIPT_HOME if not already set
if [[ -z "${LSCRIPT_HOME:-}" ]]; then
    _cfg_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
    LSCRIPT_HOME="$_cfg_dir"
    unset _cfg_dir
fi

if [[ -f "$LSCRIPT_HOME/version.txt" ]]; then
    LSCRIPT_VERSION="$(tr -d '[:space:]' < "$LSCRIPT_HOME/version.txt")"
else
    LSCRIPT_VERSION="3.2.0"
fi
export LSCRIPT_VERSION LSCRIPT_REPO LSCRIPT_BRANCH

# XDG Base Directory paths
LSCRIPT_CONFIG_DIR="${LSCRIPT_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/lscript}"
LSCRIPT_DATA_DIR="${LSCRIPT_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/lscript}"
LSCRIPT_CACHE_DIR="${LSCRIPT_CACHE_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/lscript}"

LSCRIPT_CONFIG_FILE="$LSCRIPT_CONFIG_DIR/config.env"
LSCRIPT_SHORTCUTS_FILE="$LSCRIPT_CONFIG_DIR/shortcuts.conf"
LSCRIPT_MODULES_DIR="${LSCRIPT_MODULES_DIR:-$LSCRIPT_HOME/modules}"
LSCRIPT_USER_TOOLS_DIR="${LSCRIPT_USER_TOOLS_DIR:-$LSCRIPT_CONFIG_DIR/tools.d}"
LSCRIPT_TOOLS_DIR="${LSCRIPT_TOOLS_DIR:-$LSCRIPT_DATA_DIR/tools}"
LSCRIPT_WORKSPACES_DIR="${LSCRIPT_WORKSPACES_DIR:-$LSCRIPT_DATA_DIR/workspaces}"
LSCRIPT_HANDSHAKES_DIR="$LSCRIPT_DATA_DIR/handshakes"
LSCRIPT_WORDLISTS_DIR="$LSCRIPT_DATA_DIR/wordlists"
export LSCRIPT_CONFIG_DIR LSCRIPT_DATA_DIR LSCRIPT_CACHE_DIR \
       LSCRIPT_CONFIG_FILE LSCRIPT_SHORTCUTS_FILE LSCRIPT_MODULES_DIR \
       LSCRIPT_USER_TOOLS_DIR LSCRIPT_TOOLS_DIR LSCRIPT_WORKSPACES_DIR \
       LSCRIPT_HANDSHAKES_DIR LSCRIPT_WORDLISTS_DIR

# In-memory configuration map
declare -gA LSCRIPT_CFG=()

config_defaults() {
    LSCRIPT_CFG=(
        [WLAN_IFACE]=""
        [WLAN_MON_IFACE]=""
        [ETH_IFACE]=""
        [IFTOP_IFACE]=""
        [LOGO_COLOR]="red"
        [TERMINAL_CMD]=""
        [TERMS_ACCEPTED]="no"
        [CHECK_UPDATES_ON_START]="yes"
        [ACTIVE_WORKSPACE]=""
        [ACTIVE_TARGET]=""
        [REPO]="$LSCRIPT_REPO"
        [BRANCH]="$LSCRIPT_BRANCH"
    )
}

config_init() {
    config_defaults

    if mkdir -p "$LSCRIPT_CONFIG_DIR" "$LSCRIPT_DATA_DIR" "$LSCRIPT_CACHE_DIR" \
                "$LSCRIPT_USER_TOOLS_DIR" "$LSCRIPT_TOOLS_DIR" "$LSCRIPT_WORKSPACES_DIR" \
                "$LSCRIPT_HANDSHAKES_DIR" "$LSCRIPT_WORDLISTS_DIR" 2>/dev/null; then
        if [[ -f "$LSCRIPT_CONFIG_FILE" ]]; then
            config_load
        else
            config_save
        fi
    else
        config_load
    fi

    # Allow env overrides to take precedence over config file if explicitly set
    if [[ -n "${LSCRIPT_CFG[REPO]:-}" ]]; then
        LSCRIPT_REPO="${LSCRIPT_CFG[REPO]}"
    fi
    if [[ -n "${LSCRIPT_CFG[BRANCH]:-}" ]]; then
        LSCRIPT_BRANCH="${LSCRIPT_CFG[BRANCH]}"
    fi
}

config_init_readonly() {
    config_defaults
    config_load
    if [[ -n "${LSCRIPT_CFG[REPO]:-}" ]]; then
        LSCRIPT_REPO="${LSCRIPT_CFG[REPO]}"
    fi
    if [[ -n "${LSCRIPT_CFG[BRANCH]:-}" ]]; then
        LSCRIPT_BRANCH="${LSCRIPT_CFG[BRANCH]}"
    fi
}

config_load() {
    local line key val
    [[ -f "$LSCRIPT_CONFIG_FILE" ]] || return 0
    while IFS= read -r line || [[ -n "$line" ]]; do
        # Skip empty lines and comments
        [[ -z "$line" || "$line" == \#* ]] && continue
        if [[ "$line" == *=* ]]; then
            key="${line%%=*}"
            val="${line#*=}"
            # Only accept valid uppercase/underscore keys
            if [[ "$key" =~ ^[A-Z0-9_]+$ ]]; then
                LSCRIPT_CFG["$key"]="$val"
            fi
        fi
    done < "$LSCRIPT_CONFIG_FILE"
}

config_save() {
    local tmp_file key
    mkdir -p "$LSCRIPT_CONFIG_DIR" 2>/dev/null || return 1
    tmp_file="${LSCRIPT_CONFIG_FILE}.tmp.$$"
    {
        printf '# lscript configuration file\n'
        for key in "${!LSCRIPT_CFG[@]}"; do
            printf '%s=%s\n' "$key" "${LSCRIPT_CFG[$key]}"
        done | sort
    } > "$tmp_file" 2>/dev/null || return 1
    mv "$tmp_file" "$LSCRIPT_CONFIG_FILE"
}

config_get() {
    local key="$1"
    local default_val="${2:-}"
    if [[ -n "${LSCRIPT_CFG[$key]+x}" && -n "${LSCRIPT_CFG[$key]}" ]]; then
        printf '%s' "${LSCRIPT_CFG[$key]}"
    else
        printf '%s' "$default_val"
    fi
}

config_set_memory() {
    local key="$1"
    local val="$2"
    if [[ ! "$key" =~ ^[A-Z0-9_]+$ ]]; then
        printf 'Invalid config key: %s\n' "$key" >&2
        return 1
    fi
    LSCRIPT_CFG["$key"]="$val"
}

config_set() {
    local key="$1"
    local val="$2"
    config_set_memory "$key" "$val" || return 1
    config_save
}
