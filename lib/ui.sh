#!/usr/bin/env bash
# lib/ui.sh - Terminal UI helpers, ANSI colors, prompts, and terminal launcher

if [[ -n "${_LSCRIPT_UI_SH:-}" ]]; then
    return 0
fi
_LSCRIPT_UI_SH=1

if [[ -n "${NO_COLOR:-}" ]]; then
    C_RESET=""
    C_BOLD=""
    C_RED=""
    C_GREEN=""
    C_YELLOW=""
    C_BLUE=""
    C_MAGENTA=""
    C_CYAN=""
    C_WHITE=""
    C_GRAY=""
else
    C_RESET=$'\e[0m'
    C_BOLD=$'\e[1m'
    C_RED=$'\e[1;31m'
    C_GREEN=$'\e[1;32m'
    C_YELLOW=$'\e[1;33m'
    C_BLUE=$'\e[1;34m'
    C_MAGENTA=$'\e[1;35m'
    C_CYAN=$'\e[1;36m'
    C_WHITE=$'\e[1;37m'
    C_GRAY=$'\e[0;37m'
fi
export C_RESET C_BOLD C_RED C_GREEN C_YELLOW C_BLUE C_MAGENTA C_CYAN C_WHITE C_GRAY

ui_logo_color() {
    local name="${1:-red}"
    case "${name,,}" in
        red)     printf '%s' "$C_RED" ;;
        green)   printf '%s' "$C_GREEN" ;;
        yellow)  printf '%s' "$C_YELLOW" ;;
        blue)    printf '%s' "$C_BLUE" ;;
        magenta) printf '%s' "$C_MAGENTA" ;;
        cyan)    printf '%s' "$C_CYAN" ;;
        white)   printf '%s' "$C_WHITE" ;;
        *)       printf '%s' "$C_RED" ;;
    esac
}

ui_clear() {
    if [[ -t 1 ]]; then
        clear
    fi
}

ui_set_title() {
    local title="$1"
    if [[ -t 1 ]]; then
        printf '\033]2;%s\a' "$title"
    fi
}

ui_header() {
    local title="$1"
    printf '\n%s=== %s ===%s\n\n' "$C_CYAN" "$title" "$C_RESET"
}

ui_info() {
    printf '%s[*]%s %s\n' "$C_BLUE" "$C_RESET" "$*"
}

ui_ok() {
    printf '%s[+]%s %s\n' "$C_GREEN" "$C_RESET" "$*"
}

ui_warn() {
    printf '%s[!]%s %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2
}

ui_err() {
    printf '%s[-]%s %s\n' "$C_RED" "$C_RESET" "$*" >&2
}

ui_pause() {
    local msg="${1:-Press Enter to continue...}"
    printf '\n%s%s%s' "$C_YELLOW" "$msg" "$C_RESET"
    read -r
}

ui_confirm() {
    local prompt="$1"
    local default="${2:-n}"
    local hint="[y/N]"
    local reply=""

    if [[ "${default,,}" == "y" ]]; then
        hint="[Y/n]"
    fi

    printf '%s%s %s: %s' "$C_YELLOW" "$prompt" "$hint" "$C_RESET"
    read -r reply
    reply="${reply:-$default}"
    [[ "${reply,,}" == "y" || "${reply,,}" == "yes" ]]
}

# Detect available graphical terminal emulator
detect_terminal() {
    local configured=""
    if declare -F config_get >/dev/null 2>&1; then
        configured="$(config_get TERMINAL_CMD "")"
    fi

    local -a candidates=()
    [[ -n "$configured" ]] && candidates+=("$configured")
    [[ -n "${TERMINAL:-}" ]] && candidates+=("$TERMINAL")
    candidates+=(
        ptyxis
        qterminal
        xfce4-terminal
        gnome-terminal
        konsole
        alacritty
        kitty
        wezterm
        foot
        xterm
    )

    local term
    for term in "${candidates[@]}"; do
        if command -v "$term" >/dev/null 2>&1; then
            printf '%s' "$term"
            return 0
        fi
    done

    return 1
}

# Launch a command in a new graphical terminal, or inline if headless
open_in_terminal() {
    local title="$1"
    shift
    local -a cmd=("$@")

    if [[ -z "${DISPLAY:-}" && -z "${WAYLAND_DISPLAY:-}" ]]; then
        ui_info "Headless session detected — running inline: ${cmd[*]}"
        "${cmd[@]}"
        return $?
    fi

    local term=""
    if ! term="$(detect_terminal)"; then
        ui_warn "No graphical terminal emulator found — running inline."
        "${cmd[@]}"
        return $?
    fi

    local base_term
    base_term="$(basename "$term")"

    case "$base_term" in
        ptyxis)
            "$term" --new-window --title "$title" -- "${cmd[@]}" >/dev/null 2>&1 &
            ;;
        gnome-terminal)
            "$term" --title="$title" -- "${cmd[@]}" >/dev/null 2>&1 &
            ;;
        xfce4-terminal)
            "$term" --title="$title" --hold -x "${cmd[@]}" >/dev/null 2>&1 &
            ;;
        qterminal)
            "$term" -e "${cmd[@]}" >/dev/null 2>&1 &
            ;;
        konsole)
            "$term" --hold -p "tabtitle=$title" -e "${cmd[@]}" >/dev/null 2>&1 &
            ;;
        alacritty)
            "$term" --title "$title" --hold -e "${cmd[@]}" >/dev/null 2>&1 &
            ;;
        kitty)
            "$term" --title "$title" --hold "${cmd[@]}" >/dev/null 2>&1 &
            ;;
        wezterm)
            "$term" start -- "${cmd[@]}" >/dev/null 2>&1 &
            ;;
        foot)
            "$term" --title "$title" --hold "${cmd[@]}" >/dev/null 2>&1 &
            ;;
        xterm)
            "$term" -hold -T "$title" -e "${cmd[@]}" >/dev/null 2>&1 &
            ;;
        *)
            "$term" -e "${cmd[@]}" >/dev/null 2>&1 &
            ;;
    esac
    disown 2>/dev/null || true
}
