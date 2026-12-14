#!/usr/bin/env bash
# uninstall.sh - Clean uninstaller for lscript v3

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DRY_RUN="false"
AUTO_YES="false"
PURGE="false"

usage() {
    cat <<EOF
Usage: ./uninstall.sh [OPTIONS]

Options:
  --purge      Also delete user config and data (~/.config/lscript, ~/.local/share/lscript, ~/.cache/lscript)
  --dry-run    Show what would be removed without deleting anything
  -y, --yes    Skip confirmation prompts
  -h, --help   Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --purge)   PURGE="true" ;;
        --dry-run) DRY_RUN="true" ;;
        -y|--yes)  AUTO_YES="true" ;;
        -h|--help) usage; exit 0 ;;
        *) printf 'Unknown option: %s\n' "$1" >&2; usage; exit 1 ;;
    esac
    shift
done

# shellcheck source=lib/config.sh
source "$SCRIPT_DIR/lib/config.sh"
# shellcheck source=lib/distro.sh
source "$SCRIPT_DIR/lib/distro.sh"
# shellcheck source=lib/ui.sh
source "$SCRIPT_DIR/lib/ui.sh"

run_rm() {
    if [[ "$DRY_RUN" == "true" ]]; then
        printf '[dry-run] rm %s\n' "$*"
    else
        rm "$@"
    fi
}

ui_header "Uninstalling lscript"

if [[ "$AUTO_YES" == "false" ]]; then
    if ! ui_confirm "Remove lscript command symlink(s)?" "n"; then
        ui_info "Uninstall cancelled."
        exit 0
    fi
fi

removed_any="false"
if [[ -L "${HOME}/.local/bin/l" || -f "${HOME}/.local/bin/l" ]]; then
    run_rm -f "${HOME}/.local/bin/l"
    ui_ok "Removed ${HOME}/.local/bin/l"
    removed_any="true"
fi

if [[ -L "/usr/local/bin/l" || -f "/usr/local/bin/l" ]]; then
    if [[ "$DRY_RUN" == "true" ]]; then
        printf '[dry-run] sudo rm -f /usr/local/bin/l\n'
    else
        run_privileged rm -f "/usr/local/bin/l"
    fi
    ui_ok "Removed /usr/local/bin/l"
    removed_any="true"
fi

if [[ "$removed_any" == "false" ]]; then
    ui_info "No installed 'l' command found in ~/.local/bin or /usr/local/bin."
fi

if [[ "$PURGE" == "false" && "$AUTO_YES" == "false" ]]; then
    if ui_confirm "Also delete config and data directories ($LSCRIPT_CONFIG_DIR, $LSCRIPT_DATA_DIR, $LSCRIPT_CACHE_DIR)?" "n"; then
        PURGE="true"
    fi
fi

if [[ "$PURGE" == "true" ]]; then
    for dir in "$LSCRIPT_CONFIG_DIR" "$LSCRIPT_DATA_DIR" "$LSCRIPT_CACHE_DIR"; do
        if [[ -d "$dir" ]]; then
            run_rm -rf "$dir"
            ui_ok "Removed $dir"
        fi
    done
fi

ui_ok "Uninstall complete. You may manually delete the repository folder ($SCRIPT_DIR) if no longer needed."
