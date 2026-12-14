#!/usr/bin/env bash
# lib/updater.sh - Version checker and self-updater for lscript

if [[ -n "${_LSCRIPT_UPDATER_SH:-}" ]]; then
    return 0
fi
_LSCRIPT_UPDATER_SH=1

# Compare two semver strings: returns 0 if $2 > $1, 1 otherwise
version_is_newer() {
    local current="$1"
    local remote="$2"
    [[ -n "$current" && -n "$remote" && "$current" != "$remote" ]] || return 1

    local newest
    newest="$(printf '%s\n%s\n' "$current" "$remote" | sort -V | tail -n 1)"
    [[ "$newest" == "$remote" ]]
}

updater_fetch_remote_version() {
    local url="https://raw.githubusercontent.com/${LSCRIPT_REPO}/${LSCRIPT_BRANCH}/version.txt"
    if ! command -v curl >/dev/null 2>&1; then
        ui_err "curl is required to check for updates."
        return 1
    fi
    curl -fsSL --max-time 10 "$url" 2>/dev/null | tr -d '[:space:]'
}

updater_menu() {
    ui_header "Check for Updates"
    ui_info "Repository : https://github.com/${LSCRIPT_REPO} (branch: ${LSCRIPT_BRANCH})"
    ui_info "Installed  : v${LSCRIPT_VERSION}"
    ui_info "Checking remote version..."

    local remote_ver=""
    if ! remote_ver="$(updater_fetch_remote_version)" || [[ -z "$remote_ver" ]]; then
        ui_err "Could not fetch remote version (check your network connection or repository URL)."
        return 1
    fi

    ui_info "Latest     : v${remote_ver}"

    if version_is_newer "$LSCRIPT_VERSION" "$remote_ver"; then
        ui_ok "A newer version is available: v${remote_ver}"
        if ui_confirm "Update lscript now?" "y"; then
            updater_apply
        fi
    else
        ui_ok "You are already running the latest version (v${LSCRIPT_VERSION})."
    fi
}

updater_apply() {
    if [[ ! -d "$LSCRIPT_HOME/.git" ]]; then
        ui_warn "lscript directory ($LSCRIPT_HOME) is not a git repository."
        ui_info "To update manually, re-clone: git clone https://github.com/${LSCRIPT_REPO}.git"
        return 1
    fi

    if ! command -v git >/dev/null 2>&1; then
        ui_err "git is required for automatic updates."
        return 1
    fi

    if [[ -n "$(git -C "$LSCRIPT_HOME" status --porcelain)" ]]; then
        ui_warn "Local modifications detected in $LSCRIPT_HOME."
        ui_warn "Commit or stash your changes before updating."
        return 1
    fi

    ui_info "Pulling latest changes from origin/${LSCRIPT_BRANCH}..."
    if git -C "$LSCRIPT_HOME" pull --ff-only origin "$LSCRIPT_BRANCH"; then
        ui_ok "Update complete! Restart lscript to load the new version."
    else
        ui_err "git pull failed. Please update manually in $LSCRIPT_HOME."
        return 1
    fi
}
