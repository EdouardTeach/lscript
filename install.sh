#!/usr/bin/env bash
# install.sh - Multi-distro installer for lscript v3 (Bash, Zsh, Fish)

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_MODE="user"
DRY_RUN="false"
AUTO_YES="false"

usage() {
    cat <<EOF
Usage: ./install.sh [OPTIONS]

Options:
  --user       Install symlink into ~/.local/bin/l (default, no root required)
  --system     Install symlink into /usr/local/bin/l (uses sudo)
  --dry-run    Show what would be done without modifying anything
  -y, --yes    Skip interactive prompts
  -h, --help   Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --user)    INSTALL_MODE="user" ;;
        --system)  INSTALL_MODE="system" ;;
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

detect_distro

ui_header "Installing lscript v${LSCRIPT_VERSION}"
ui_info "Detected OS      : $DISTRO_NAME ($DISTRO_FAMILY)"
ui_info "Package manager  : $PKG_MANAGER"
ui_info "Install mode     : $INSTALL_MODE"
ui_info "Source directory : $SCRIPT_DIR"

if [[ "$INSTALL_MODE" == "system" ]]; then
    TARGET_BIN_DIR="/usr/local/bin"
else
    TARGET_BIN_DIR="${HOME}/.local/bin"
fi
TARGET_LINK="${TARGET_BIN_DIR}/l"

run_step() {
    if [[ "$DRY_RUN" == "true" ]]; then
        printf '[dry-run] %s\n' "$*"
    else
        "$@"
    fi
}

# Ensure scripts are executable
run_step chmod +x "$SCRIPT_DIR/bin/l" "$SCRIPT_DIR/install.sh" "$SCRIPT_DIR/uninstall.sh"

# Install symlink
if [[ "$INSTALL_MODE" == "system" ]]; then
    run_step run_privileged mkdir -p "$TARGET_BIN_DIR"
    run_step run_privileged ln -sfn "$SCRIPT_DIR/bin/l" "$TARGET_LINK"
else
    run_step mkdir -p "$TARGET_BIN_DIR"
    run_step ln -sfn "$SCRIPT_DIR/bin/l" "$TARGET_LINK"
fi
ui_ok "Linked $TARGET_LINK -> $SCRIPT_DIR/bin/l"

# Ensure ~/.local/bin is in PATH for user installs (Bash, Zsh, Fish)
ensure_path_in_rc() {
    local rc_file="$1"
    local line="$2"
    [[ -f "$rc_file" ]] || return 0
    if grep -Fq '.local/bin' "$rc_file" 2>/dev/null; then
        return 0
    fi
    if [[ "$DRY_RUN" == "true" ]]; then
        printf '[dry-run] Append PATH update to %s\n' "$rc_file"
    else
        printf '\n# Added by lscript installer\n%s\n' "$line" >> "$rc_file"
        ui_ok "Updated PATH in $rc_file"
    fi
}

if [[ "$INSTALL_MODE" == "user" ]]; then
    case ":${PATH}:" in
        *":${TARGET_BIN_DIR}:"*)
            ui_ok "$TARGET_BIN_DIR is already in PATH."
            ;;
        *)
            ui_warn "$TARGET_BIN_DIR is not currently in your PATH."
            # shellcheck disable=SC2016
            ensure_path_in_rc "${HOME}/.bashrc" 'export PATH="$HOME/.local/bin:$PATH"'
            # shellcheck disable=SC2016
            ensure_path_in_rc "${HOME}/.zshrc" 'export PATH="$HOME/.local/bin:$PATH"'
            if [[ -f "${HOME}/.config/fish/config.fish" ]]; then
                # shellcheck disable=SC2016
                ensure_path_in_rc "${HOME}/.config/fish/config.fish" 'fish_add_path $HOME/.local/bin'
            fi
            ;;
    esac
fi

# Initialize XDG directories
if [[ "$DRY_RUN" == "true" ]]; then
    printf '[dry-run] Initialize config in %s\n' "$LSCRIPT_CONFIG_DIR"
else
    config_init
fi

# Check core dependencies
missing_deps=()
for dep in ip curl git; do
    if ! command -v "$dep" >/dev/null 2>&1; then
        missing_deps+=("$dep")
    fi
done

if [[ "${#missing_deps[@]}" -gt 0 ]]; then
    ui_warn "Missing recommended commands: ${missing_deps[*]}"
    if [[ "$DRY_RUN" == "false" && "$AUTO_YES" == "false" ]]; then
        if ui_confirm "Attempt to install missing dependencies via $PKG_MANAGER?" "y"; then
            pkg_install "${missing_deps[@]}" || ui_warn "Some dependencies could not be installed automatically."
        fi
    fi
else
    ui_ok "All core dependencies (ip, curl, git) are available."
fi

printf '\n'
ui_ok "Installation complete! Run 'l' (or 'l --doctor') to get started."
