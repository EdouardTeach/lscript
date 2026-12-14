#!/usr/bin/env bash
# lib/tools.sh - Kali-aligned declarative tools catalog, OS scanner & multi-source installer

if [[ -n "${_LSCRIPT_TOOLS_SH:-}" ]]; then
    return 0
fi
_LSCRIPT_TOOLS_SH=1

# Ordered Kali category registry: key|Display Title|kali_metapackage
LSCRIPT_TOOL_CATEGORIES=(
    "osint|OSINT & Passive Reconnaissance|kali-tools-information-gathering"
    "information-gathering|Network Recon & Enumeration|kali-tools-information-gathering"
    "vulnerability|Vulnerability Analysis|kali-tools-vulnerability"
    "web|Web Applications|kali-tools-web"
    "passwords|Password Auditing & Wordlists|kali-tools-passwords"
    "wireless|Wireless Auditing|kali-tools-wireless"
    "sniffing-spoofing|Sniffing, Packets & TLS Analysis|kali-tools-sniffing-spoofing"
    "reverse-engineering|Reverse Engineering|kali-tools-reverse-engineering"
    "forensics|Digital Forensics|kali-tools-forensics"
    "reporting|Reporting & Documentation|kali-tools-reporting"
    "utils|System & Privacy Utilities|"
)

# Official Kali meta-profiles (available on Kali Linux via apt)
LSCRIPT_KALI_PROFILES=(
    "kali-tools-top10|Top 10 most commonly used Kali security tools"
    "kali-linux-default|Default Kali Linux desktop toolset"
    "kali-linux-large|Extended Kali Linux toolset"
    "kali-linux-headless|Default Kali toolset without GUI packages"
)

# Associative maps populated from modules/*/*.conf and ~/.config/lscript/tools.d/*.conf
declare -ga LSCRIPT_TOOL_IDS=()
declare -gA TOOL_CAT=()
declare -gA TOOL_BIN=()
declare -gA TOOL_DESC=()
declare -gA TOOL_PKG=()
declare -gA TOOL_BREW=()
declare -gA TOOL_PIPX=()
declare -gA TOOL_GO=()
declare -gA TOOL_GIT_REPO=()
declare -gA TOOL_GIT_BIN=()
declare -gA TOOL_PRIV=()
declare -gA TOOL_SOURCE_FILE=()
_LSCRIPT_TOOLS_LOADED="false"

# Normalize legacy/short category aliases to canonical Kali category keys
tools_normalize_category() {
    local raw="${1,,}"
    case "$raw" in
        osint|passive)                                  printf 'osint' ;;
        info|recon|network|information-gathering)       printf 'information-gathering' ;;
        vuln|vulns|vulnerability)                       printf 'vulnerability' ;;
        web)                                            printf 'web' ;;
        pass|password|passwords)                        printf 'passwords' ;;
        wifi|wireless)                                  printf 'wireless' ;;
        analysis|sniff|sniffing|spoofing|tls|sniffing-spoofing) printf 'sniffing-spoofing' ;;
        re|rev|reverse|reverse-engineering)             printf 'reverse-engineering' ;;
        forensic|forensics)                             printf 'forensics' ;;
        report|reporting)                               printf 'reporting' ;;
        util|utils)                                     printf 'utils' ;;
        *)                                              printf '%s' "$raw" ;;
    esac
}

tools_category_metapkg() {
    local cat
    cat="$(tools_normalize_category "$1")"
    local entry key _title meta
    for entry in "${LSCRIPT_TOOL_CATEGORIES[@]}"; do
        IFS='|' read -r key _title meta <<< "$entry"
        if [[ "$key" == "$cat" ]]; then
            printf '%s' "$meta"
            return 0
        fi
    done
    return 1
}

tools_category_title() {
    local cat
    cat="$(tools_normalize_category "$1")"
    local entry key title _meta
    for entry in "${LSCRIPT_TOOL_CATEGORIES[@]}"; do
        IFS='|' read -r key title _meta <<< "$entry"
        if [[ "$key" == "$cat" ]]; then
            printf '%s' "$title"
            return 0
        fi
    done
    return 1
}

_tools_load_file() {
    local file="$1"
    local line key val
    local id="" cat="" bin="" desc="" pkg="" brew="" pipx="" go_pkg="" git_repo="" git_bin="" priv="false"

    while IFS= read -r line || [[ -n "$line" ]]; do
        [[ -z "$line" || "$line" == \#* ]] && continue
        if [[ "$line" == *=* ]]; then
            key="${line%%=*}"
            val="${line#*=}"
            case "$key" in
                ID)          id="$val" ;;
                CATEGORY)    cat="$(tools_normalize_category "$val")" ;;
                BINARY)      bin="$val" ;;
                DESCRIPTION) desc="$val" ;;
                PKG)         pkg="$val" ;;
                BREW)        brew="$val" ;;
                PIPX)        pipx="$val" ;;
                GO)          go_pkg="$val" ;;
                GIT_REPO)    git_repo="$val" ;;
                GIT_BIN)     git_bin="$val" ;;
                PRIVILEGED)  priv="$val" ;;
            esac
        fi
    done < "$file"

    [[ -n "$id" && -n "$cat" && -n "$bin" ]] || return 1

    if [[ -z "${TOOL_CAT[$id]+x}" ]]; then
        LSCRIPT_TOOL_IDS+=("$id")
    fi

    TOOL_CAT["$id"]="$cat"
    TOOL_BIN["$id"]="$bin"
    TOOL_DESC["$id"]="${desc:-$id}"
    TOOL_PKG["$id"]="$pkg"
    TOOL_BREW["$id"]="$brew"
    TOOL_PIPX["$id"]="$pipx"
    TOOL_GO["$id"]="$go_pkg"
    TOOL_GIT_REPO["$id"]="$git_repo"
    TOOL_GIT_BIN["$id"]="$git_bin"
    TOOL_PRIV["$id"]="$priv"
    TOOL_SOURCE_FILE["$id"]="$file"
}

tools_load_modules() {
    local force="${1:-false}"
    if [[ "$_LSCRIPT_TOOLS_LOADED" == "true" && "$force" != "true" ]]; then
        return 0
    fi

    LSCRIPT_TOOL_IDS=()
    TOOL_CAT=()
    TOOL_BIN=()
    TOOL_DESC=()
    TOOL_PKG=()
    TOOL_BREW=()
    TOOL_PIPX=()
    TOOL_GO=()
    TOOL_GIT_REPO=()
    TOOL_GIT_BIN=()
    TOOL_PRIV=()
    TOOL_SOURCE_FILE=()

    local f
    if [[ -d "$LSCRIPT_MODULES_DIR" ]]; then
        for f in "$LSCRIPT_MODULES_DIR"/*/*.conf; do
            [[ -f "$f" ]] || continue
            _tools_load_file "$f" || true
        done
    fi

    # User-defined custom modules override built-in ones if matching ID
    if [[ -d "$LSCRIPT_USER_TOOLS_DIR" ]]; then
        for f in "$LSCRIPT_USER_TOOLS_DIR"/*.conf; do
            [[ -f "$f" ]] || continue
            _tools_load_file "$f" || true
        done
    fi

    _LSCRIPT_TOOLS_LOADED="true"
}

tools_exists() {
    local id="$1"
    tools_load_modules
    [[ -n "${TOOL_CAT[$id]+x}" ]]
}

tools_is_installed() {
    local id="$1"
    tools_load_modules
    [[ -n "${TOOL_CAT[$id]+x}" ]] || return 1

    local bin="${TOOL_BIN[$id]}"
    if command -v "$bin" >/dev/null 2>&1; then
        return 0
    fi

    # Check git-managed tool directory or wordlist dataset (e.g. seclists)
    if [[ -d "$LSCRIPT_TOOLS_DIR/$id" ]]; then
        return 0
    fi
    if [[ "$id" == "seclists" && ( -d "$LSCRIPT_WORDLISTS_DIR/seclists" || -d "/usr/share/seclists" ) ]]; then
        return 0
    fi

    return 1
}

# Print ordered list of available install backends for a tool (one per line)
tools_available_backends() {
    local id="$1"
    tools_load_modules
    [[ -n "${TOOL_CAT[$id]+x}" ]] || return 1

    local has_brew="false" has_pipx="false" has_go="false" has_git="false" has_pkg="false"
    [[ -n "${TOOL_BREW[$id]:-}" ]] && command -v brew >/dev/null 2>&1 && has_brew="true"
    [[ -n "${TOOL_PIPX[$id]:-}" ]] && command -v pipx >/dev/null 2>&1 && has_pipx="true"
    [[ -n "${TOOL_GO[$id]:-}" ]] && command -v go >/dev/null 2>&1 && has_go="true"
    [[ -n "${TOOL_GIT_REPO[$id]:-}" ]] && command -v git >/dev/null 2>&1 && has_git="true"
    [[ -n "${TOOL_PKG[$id]:-}" && "$PKG_MANAGER" != "unknown" ]] && has_pkg="true"

    if [[ "${IS_IMMUTABLE:-false}" == "true" ]]; then
        # Prefer user-space installs on immutable systems (no reboot/layering needed)
        [[ "$has_brew" == "true" ]] && printf 'brew\n'
        [[ "$has_pipx" == "true" ]] && printf 'pipx\n'
        [[ "$has_go" == "true" ]] && printf 'go\n'
        [[ "$has_git" == "true" ]] && printf 'git\n'
        [[ "$has_pkg" == "true" ]] && printf 'pkg\n'
    else
        [[ "$has_pkg" == "true" ]] && printf 'pkg\n'
        [[ "$has_brew" == "true" ]] && printf 'brew\n'
        [[ "$has_pipx" == "true" ]] && printf 'pipx\n'
        [[ "$has_go" == "true" ]] && printf 'go\n'
        [[ "$has_git" == "true" ]] && printf 'git\n'
    fi
    return 0
}

tools_primary_backend() {
    local id="$1"
    local first
    first="$(tools_available_backends "$id" | head -n 1)"
    if [[ -n "$first" ]]; then
        printf '%s' "$first"
        return 0
    fi
    return 1
}

_tools_install_via_git() {
    local id="$1"
    local repo="${TOOL_GIT_REPO[$id]}"
    local git_bin="${TOOL_GIT_BIN[$id]:-}"
    local bin="${TOOL_BIN[$id]}"
    local dest="$LSCRIPT_TOOLS_DIR/$id"

    if [[ "$id" == "seclists" ]]; then
        dest="$LSCRIPT_WORDLISTS_DIR/seclists"
    fi

    mkdir -p "$(dirname "$dest")"
    if [[ -d "$dest/.git" ]]; then
        ui_info "Updating existing clone in $dest..."
        git -C "$dest" pull --ff-only
    else
        ui_info "Cloning $repo -> $dest..."
        git clone --depth 1 "$repo" "$dest" || return 1
    fi

    if [[ -n "$git_bin" && -f "$dest/$git_bin" ]]; then
        chmod +x "$dest/$git_bin"
        mkdir -p "$HOME/.local/bin"
        ln -sfn "$dest/$git_bin" "$HOME/.local/bin/$bin"
        ui_ok "Linked $HOME/.local/bin/$bin -> $dest/$git_bin"
    fi
}

tools_install() {
    local id="$1"
    tools_load_modules
    if ! tools_exists "$id"; then
        ui_err "Unknown tool: $id"
        return 1
    fi

    local desc="${TOOL_DESC[$id]}"
    local -a backends=()
    local b
    while IFS= read -r b; do
        [[ -n "$b" ]] && backends+=("$b")
    done < <(tools_available_backends "$id")

    if [[ "${#backends[@]}" -eq 0 ]]; then
        ui_err "No available install backend for '$id' on $DISTRO_NAME."
        [[ -n "${TOOL_BREW[$id]:-}" ]] && ui_info "  Homebrew : brew install ${TOOL_BREW[$id]}"
        [[ -n "${TOOL_PIPX[$id]:-}" ]] && ui_info "  pipx     : pipx install ${TOOL_PIPX[$id]}"
        [[ -n "${TOOL_GO[$id]:-}" ]]   && ui_info "  Go       : go install ${TOOL_GO[$id]}"
        [[ -n "${TOOL_GIT_REPO[$id]:-}" ]] && ui_info "  Git      : ${TOOL_GIT_REPO[$id]}"
        return 1
    fi

    ui_info "Installing $id ($desc)..."
    for b in "${backends[@]}"; do
        ui_info "Trying backend: $b"
        case "$b" in
            pkg)
                if pkg_install "${TOOL_PKG[$id]}"; then
                    ui_ok "$id installed via $PKG_MANAGER."
                    return 0
                fi
                ;;
            brew)
                if brew install "${TOOL_BREW[$id]}"; then
                    ui_ok "$id installed via Homebrew."
                    return 0
                fi
                ;;
            pipx)
                if pipx install "${TOOL_PIPX[$id]}"; then
                    ui_ok "$id installed via pipx."
                    return 0
                fi
                ;;
            go)
                if go install "${TOOL_GO[$id]}"; then
                    ui_ok "$id installed via Go."
                    return 0
                fi
                ;;
            git)
                if _tools_install_via_git "$id"; then
                    ui_ok "$id installed via Git."
                    return 0
                fi
                ;;
        esac
        ui_warn "Backend '$b' failed for $id; checking fallbacks..."
    done

    ui_err "All install backends failed for $id."
    return 1
}

# Discover extra pre-installed Kali desktop tools in /usr/share/applications/kali-*.desktop
tools_discover_os_kali_desktop() {
    local apps_dir="${LSCRIPT_KALI_APPLICATIONS_DIR:-/usr/share/applications}"
    [[ -d "$apps_dir" ]] || return 0
    tools_load_modules

    local file base tool_id name exec_line bin_name comment cat_raw mapped_cat
    for file in "$apps_dir"/kali-*.desktop; do
        [[ -f "$file" ]] || continue
        base="$(basename "$file" .desktop)"
        tool_id="${base#kali-}"
        tool_id="${tool_id,,}"
        # Skip if already tracked in built-in or user modules
        [[ -n "${TOOL_CAT[$tool_id]+x}" ]] && continue

        name=""
        exec_line=""
        comment=""
        cat_raw=""
        local line
        while IFS= read -r line || [[ -n "$line" ]]; do
            case "$line" in
                Name=*)       [[ -z "$name" ]] && name="${line#Name=}" ;;
                Exec=*)       [[ -z "$exec_line" ]] && exec_line="${line#Exec=}" ;;
                Comment=*)    [[ -z "$comment" ]] && comment="${line#Comment=}" ;;
                Categories=*) [[ -z "$cat_raw" ]] && cat_raw="${line#Categories=}" ;;
            esac
        done < "$file"

        # Extract likely binary name from Exec line (strip sh -c / qterminal wrappers)
        bin_name="$tool_id"
        if ! command -v "$bin_name" >/dev/null 2>&1; then
            local candidate
            candidate="$(printf '%s' "$exec_line" | awk '{for(i=1;i<=NF;i++){if($i !~ /^(sh|bash|zsh|sudo|kali-exec|-c|-e|exec)$/){gsub(/["'\'';]/,"",$i); print $i; exit}}}')"
            if [[ -n "$candidate" ]] && command -v "$candidate" >/dev/null 2>&1; then
                bin_name="$candidate"
            fi
        fi

        # Map Kali .desktop Categories to lscript category
        mapped_cat="utils"
        case "${cat_raw,,}" in
            *01-info-gathering*|*information*) mapped_cat="information-gathering" ;;
            *02-vulnerability*|*vuln*)         mapped_cat="vulnerability" ;;
            *03-webapp*|*web*)                 mapped_cat="web" ;;
            *05-password*|*password*)          mapped_cat="passwords" ;;
            *06-wireless*|*wireless*)          mapped_cat="wireless" ;;
            *07-reverse*|*reverse*)            mapped_cat="reverse-engineering" ;;
            *09-sniffing*|*sniff*|*spoof*)     mapped_cat="sniffing-spoofing" ;;
            *11-forensics*|*forensic*)         mapped_cat="forensics" ;;
            *12-reporting*|*report*)           mapped_cat="reporting" ;;
        esac

        printf '%s|%s|%s|%s\n' "$tool_id" "$mapped_cat" "$bin_name" "${comment:-${name:-$tool_id}}"
    done
}

# Import discovered OS Kali .desktop tools into ~/.config/lscript/tools.d/
tools_import_os_kali_tools() {
    local count=0 line id cat bin desc
    while IFS='|' read -r id cat bin desc; do
        [[ -n "$id" ]] || continue
        if [[ ! "$id" =~ ^[a-z0-9][a-z0-9_-]*$ ]]; then
            continue
        fi
        tools_create_custom_module "$id" "$cat" "$bin" "$desc" "$id" "" "" "" "" "" "false" >/dev/null
        count=$((count + 1))
    done < <(tools_discover_os_kali_desktop)

    if [[ "$count" -gt 0 ]]; then
        ui_ok "Imported $count Kali tool(s) from OS into $LSCRIPT_USER_TOOLS_DIR."
    else
        ui_info "No additional Kali desktop tools found to import."
    fi
}

# Scan the OS for all already-installed Kali/security tools grouped by category
tools_scan_installed() {
    tools_load_modules
    ui_header "Installed Kali & Security Tools on ${DISTRO_NAME}"

    local total_all=0 installed_all=0
    local entry cat_key cat_title meta id bin_path

    for entry in "${LSCRIPT_TOOL_CATEGORIES[@]}"; do
        IFS='|' read -r cat_key cat_title meta <<< "$entry"
        local -a found_in_cat=()
        local cat_total=0

        for id in $(printf '%s\n' "${LSCRIPT_TOOL_IDS[@]}" | sort); do
            [[ "${TOOL_CAT[$id]}" == "$cat_key" ]] || continue
            cat_total=$((cat_total + 1))
            total_all=$((total_all + 1))
            if tools_is_installed "$id"; then
                installed_all=$((installed_all + 1))
                bin_path="$(command -v "${TOOL_BIN[$id]}" 2>/dev/null || printf 'installed')"
                found_in_cat+=("${id} (${bin_path})")
            fi
        done

        printf '%s%s%s [%d/%d]' "$C_CYAN" "$cat_title" "$C_RESET" "${#found_in_cat[@]}" "$cat_total"
        [[ -n "$meta" ]] && printf ' %s(%s)%s' "$C_GRAY" "$meta" "$C_RESET"
        printf '\n'

        if [[ "${#found_in_cat[@]}" -eq 0 ]]; then
            printf '    %s(none installed)%s\n' "$C_GRAY" "$C_RESET"
        else
            local item
            for item in "${found_in_cat[@]}"; do
                printf '    %s[OK]%s %s\n' "$C_GREEN" "$C_RESET" "$item"
            done
        fi
    done

    # Also report any extra Kali .desktop tools discovered on Kali OS
    local -a extra_kali=()
    local kline
    while IFS= read -r kline; do
        [[ -n "$kline" ]] && extra_kali+=("$kline")
    done < <(tools_discover_os_kali_desktop)

    if [[ "${#extra_kali[@]}" -gt 0 ]]; then
        printf '\n%sAdditional Kali OS tools discovered (%d):%s\n' "$C_YELLOW" "${#extra_kali[@]}" "$C_RESET"
        local kid kcat kbin kdesc
        for kline in "${extra_kali[@]}"; do
            IFS='|' read -r kid kcat kbin kdesc <<< "$kline"
            printf '    %s[+]%s %-18s [%-21s] %s\n' "$C_GREEN" "$C_RESET" "$kid" "$kcat" "$kdesc"
        done
        printf '  Tip: Run "l --import-kali" to register these in ~/.config/lscript/tools.d/\n'
    fi

    printf '\n'
    ui_ok "Summary: ${installed_all}/${total_all} cataloged tools currently installed on this OS."
}

tools_list_categories() {
    tools_load_modules
    ui_header "Kali Tool Categories (${#LSCRIPT_TOOL_IDS[@]} modules)"

    local entry cat_key cat_title meta counts
    for entry in "${LSCRIPT_TOOL_CATEGORIES[@]}"; do
        IFS='|' read -r cat_key cat_title meta <<< "$entry"
        counts="$(tools_count_in_category "$cat_key")"
        printf '  %-22s %s[%5s]%s %-34s %s%s%s\n' \
            "$cat_key" "$C_YELLOW" "$counts" "$C_RESET" "$cat_title" "$C_GRAY" "${meta:-custom}" "$C_RESET"
    done
    printf '\n  Install a category: l --install-category <category>\n'
}

tools_install_metapackage() {
    local category
    category="$(tools_normalize_category "$1")"
    local title meta
    if ! title="$(tools_category_title "$category")"; then
        ui_err "Unknown category: '$1'. Run 'l --list-categories' to see valid categories."
        return 1
    fi
    meta="$(tools_category_metapkg "$category" 2>/dev/null || true)"
    if [[ -z "$meta" ]]; then
        ui_warn "Category '$title' has no official Kali metapackage. Use 'all' or install tools individually."
        return 1
    fi

    ui_header "Kali Metapackage Installer — $meta"
    if [[ "$DISTRO_ID" == "kali" ]]; then
        ui_info "Installing official Kali metapackage: $meta"
        pkg_install "$meta"
        return $?
    fi

    ui_warn "Official metapackage '$meta' is only natively available on Kali Linux (current OS: $DISTRO_NAME)."
    if command -v distrobox >/dev/null 2>&1; then
        ui_info "Option 1: Install '$meta' inside a Kali Distrobox container."
    fi
    ui_info "Option 2: Install the equivalent tools in '$title' one by one via $PKG_MANAGER / brew / pipx / go / git."
    if [[ "${LSCRIPT_AUTO_YES:-false}" == "true" ]] || ui_confirm "Install the individual tools of '$title' on $DISTRO_NAME instead?" "y"; then
        tools_install_category_tools "$category"
    fi
}

tools_install_category_tools() {
    local category
    category="$(tools_normalize_category "$1")"
    tools_load_modules

    local title meta
    if ! title="$(tools_category_title "$category")"; then
        ui_err "Unknown category: '$1'. Run 'l --list-categories' to see valid categories."
        return 1
    fi
    meta="$(tools_category_metapkg "$category" 2>/dev/null || true)"

    local -a targets=()
    local id
    for id in $(printf '%s\n' "${LSCRIPT_TOOL_IDS[@]}" | sort); do
        [[ "${TOOL_CAT[$id]}" == "$category" ]] || continue
        if ! tools_is_installed "$id"; then
            targets+=("$id")
        fi
    done

    if [[ "${#targets[@]}" -eq 0 ]]; then
        ui_ok "All tools in category '$category' are already installed!"
        return 0
    fi

    ui_header "Category Installer — $title (${#targets[@]} missing)"
    [[ -n "$meta" ]] && ui_info "Kali equivalent metapackage: $meta"
    printf '  Tools to install: %s\n\n' "${targets[*]}"

    if [[ "${LSCRIPT_AUTO_YES:-false}" != "true" ]]; then
        ui_confirm "Proceed with installing ${#targets[@]} tool(s) one by one?" "y" || return 0
    fi

    local ok_count=0 fail_count=0
    for id in "${targets[@]}"; do
        if tools_install "$id"; then
            ok_count=$((ok_count + 1))
        else
            fail_count=$((fail_count + 1))
        fi
    done

    printf '\n'
    ui_info "Category install finished: ${C_GREEN}${ok_count} installed${C_RESET}, ${C_RED}${fail_count} failed${C_RESET}."
}

tools_install_category() {
    local category
    category="$(tools_normalize_category "$1")"
    tools_load_modules

    local title meta
    if ! title="$(tools_category_title "$category")"; then
        ui_err "Unknown category: '$1'. Run 'l --list-categories' to see valid categories."
        return 1
    fi
    meta="$(tools_category_metapkg "$category" 2>/dev/null || true)"

    # On Kali Linux, offer choosing between official metapackage and tool-by-tool installation
    if [[ "$DISTRO_ID" == "kali" && -n "$meta" ]]; then
        ui_header "Kali Category Installer — $title"
        ui_info "Official Kali metapackage available: ${C_YELLOW}${meta}${C_RESET}"
        if [[ "${LSCRIPT_AUTO_YES:-false}" == "true" ]] || ui_confirm "Install official Kali metapackage '$meta' via apt? (choose 'n' for tool-by-tool)" "y"; then
            pkg_install "$meta"
            return $?
        fi
    fi

    tools_install_category_tools "$category"
}

tools_setup_kali_distrobox() {
    ui_header "Kali Linux Distrobox Container"
    if ! command -v distrobox >/dev/null 2>&1; then
        ui_warn "distrobox is not installed on this system."
        ui_info "Install distrobox to run a full Kali Linux container cleanly on $DISTRO_NAME."
        return 1
    fi

    if distrobox list 2>/dev/null | grep -qw "kali"; then
        ui_ok "A Distrobox container named 'kali' already exists!"
        ui_info "Enter it with: distrobox enter kali"
        if ui_confirm "Open 'distrobox enter kali' now?" "y"; then
            distrobox enter kali
        fi
        return 0
    fi

    ui_info "This will create an isolated Kali Linux container using:"
    printf '  distrobox create --image docker.io/kalilinux/kali-rolling --name kali\n\n'
    ui_info "Inside it you can run: sudo apt update && sudo apt install kali-tools-top10"
    if ui_confirm "Create the 'kali' Distrobox container now?" "y"; then
        distrobox create --image docker.io/kalilinux/kali-rolling --name kali
    fi
}

tools_kali_profiles_menu() {
    while true; do
        ui_clear
        ui_header "Kali Linux Category & Profile Installer"
        ui_info "Current OS: ${DISTRO_NAME} (family: ${DISTRO_FAMILY}, pkg: ${PKG_MANAGER})"
        printf '\n'

        if [[ "$DISTRO_ID" == "kali" ]]; then
            printf '%sOfficial Kali Meta-Profiles (apt):%s\n' "$C_BOLD" "$C_RESET"
            local i=1 entry pkg desc
            for entry in "${LSCRIPT_KALI_PROFILES[@]}"; do
                IFS='|' read -r pkg desc <<< "$entry"
                printf '  %sp%d)%s %-22s %s\n' "$C_CYAN" "$i" "$C_RESET" "$pkg" "$desc"
                i=$((i + 1))
            done
            printf '\n'
        elif [[ "$IS_IMMUTABLE" == "true" ]] || command -v distrobox >/dev/null 2>&1; then
            printf '  %sd)%s Setup / Enter Kali Linux Distrobox container (official kali-tools-* on %s)\n\n' \
                "$C_CYAN" "$C_RESET" "$DISTRO_NAME"
        fi

        printf '%sOpen a Kali Section (install metapackage OR tools one by one):%s\n' "$C_BOLD" "$C_RESET"
        local idx=1 centry ckey ctitle cmeta counts
        for centry in "${LSCRIPT_TOOL_CATEGORIES[@]}"; do
            IFS='|' read -r ckey ctitle cmeta <<< "$centry"
            counts="$(tools_count_in_category "$ckey")"
            printf '  %s%2d)%s %-36s %s[%5s]%s %s%s%s\n' \
                "$C_YELLOW" "$idx" "$C_RESET" "$ctitle" "$C_GREEN" "$counts" "$C_RESET" "$C_GRAY" "${cmeta:-}" "$C_RESET"
            idx=$((idx + 1))
        done

        printf '\n  %sm <num>%s Install metapackage directly   %ss)%s Scan OS tools   %s0)%s Back\n\n' \
            "$C_CYAN" "$C_RESET" "$C_CYAN" "$C_RESET" "$C_YELLOW" "$C_RESET"

        local choice
        read -r -p "Choose: " choice
        case "$choice" in
            0|q|b|"") return 0 ;;
            s)
                tools_scan_installed
                ui_pause
                ;;
            d)
                tools_setup_kali_distrobox
                ui_pause
                ;;
            p1|p2|p3|p4)
                if [[ "$DISTRO_ID" == "kali" ]]; then
                    local pidx="${choice#p}"
                    local pentry="${LSCRIPT_KALI_PROFILES[$((pidx - 1))]}"
                    local ppkg="${pentry%%|*}"
                    pkg_install "$ppkg"
                else
                    ui_warn "Official Kali meta-profiles require Kali Linux (or a Kali Distrobox container)."
                fi
                ui_pause
                ;;
            m[[:space:]]*)
                local mnum="${choice#m}"
                mnum="${mnum//[[:space:]]/}"
                if [[ "$mnum" =~ ^[0-9]+$ ]] && (( mnum >= 1 && mnum <= ${#LSCRIPT_TOOL_CATEGORIES[@]} )); then
                    local msel="${LSCRIPT_TOOL_CATEGORIES[$((mnum - 1))]}"
                    tools_install_metapackage "${msel%%|*}"
                    ui_pause
                else
                    ui_warn "Invalid section number."
                    sleep 1
                fi
                ;;
            [1-9]|10|11)
                if (( choice >= 1 && choice <= ${#LSCRIPT_TOOL_CATEGORIES[@]} )); then
                    local sel="${LSCRIPT_TOOL_CATEGORIES[$((choice - 1))]}"
                    IFS='|' read -r ckey ctitle cmeta <<< "$sel"
                    tools_category_menu "$ckey" "$ctitle"
                fi
                ;;
            *)
                ui_warn "Invalid choice."
                sleep 1
                ;;
        esac
    done
}

tools_search() {
    local query="${1:-}"
    tools_load_modules

    if [[ -z "$query" ]]; then
        read -r -p "Search tools (name, category, or keyword): " query
    fi
    [[ -z "$query" ]] && return 0

    local q_lower="${query,,}"
    local id found=0 status_tag backend

    ui_header "Search Results for '$query'"
    for id in $(printf '%s\n' "${LSCRIPT_TOOL_IDS[@]}" | sort); do
        local hay="${id,,} ${TOOL_CAT[$id],,} ${TOOL_DESC[$id],,}"
        if [[ "$hay" == *"$q_lower"* ]]; then
            found=$((found + 1))
            if tools_is_installed "$id"; then
                status_tag="${C_GREEN}[OK]${C_RESET}"
            else
                status_tag="${C_RED}[--]${C_RESET}"
            fi
            backend="$(tools_primary_backend "$id" 2>/dev/null || printf 'manual')"
            printf '  %-16s %s [%-21s] (%-4s) %s\n' \
                "$id" "$status_tag" "${TOOL_CAT[$id]}" "${backend:-n/a}" "${TOOL_DESC[$id]}"
        fi
    done

    if [[ "$found" -eq 0 ]]; then
        ui_warn "No tools matched '$query'."
    else
        printf '\n  %d match(es). Run: l --install <tool>\n' "$found"
    fi
}

tools_update_all() {
    tools_load_modules
    ui_header "Update Installed Tools"

    local dir updated_git=0
    for dir in "$LSCRIPT_TOOLS_DIR"/* "$LSCRIPT_WORDLISTS_DIR"/*; do
        if [[ -d "$dir/.git" ]]; then
            ui_info "Updating git tool: $(basename "$dir")"
            if git -C "$dir" pull --ff-only; then
                updated_git=$((updated_git + 1))
            else
                ui_warn "Failed to update $(basename "$dir")"
            fi
        fi
    done
    [[ "$updated_git" -eq 0 ]] && ui_info "No git-cloned tools found in $LSCRIPT_TOOLS_DIR."

    if command -v pipx >/dev/null 2>&1; then
        ui_info "Upgrading pipx tools..."
        pipx upgrade-all || ui_warn "pipx upgrade-all reported an error."
    fi

    if command -v brew >/dev/null 2>&1; then
        if [[ "${LSCRIPT_AUTO_YES:-false}" == "true" ]] || ui_confirm "Update Homebrew formulas (brew update && brew upgrade)?" "n"; then
            brew update && brew upgrade
        fi
    fi

    if [[ "$PKG_MANAGER" != "rpm-ostree" && "$PKG_MANAGER" != "unknown" ]]; then
        if [[ "${LSCRIPT_AUTO_YES:-false}" == "true" ]] || ui_confirm "Refresh system package cache ($PKG_MANAGER)?" "n"; then
            pkg_update_cache
        fi
    fi

    ui_ok "Tools update completed."
}

# Detect outdated installed catalog tools; outputs lines of: backend|tool_id|detail
tools_find_outdated() {
    tools_load_modules

    # Build lookup maps from package/brew name -> tool id
    local -A pkg_to_id=()
    local -A brew_to_id=()
    local id mapped_pkg
    for id in "${LSCRIPT_TOOL_IDS[@]}"; do
        if [[ -n "${TOOL_PKG[$id]:-}" ]]; then
            mapped_pkg="$(pkg_name_for_distro "${TOOL_PKG[$id]}")"
            pkg_to_id["$mapped_pkg"]="$id"
            pkg_to_id["${TOOL_PKG[$id]}"]="$id"
        fi
        if [[ -n "${TOOL_BREW[$id]:-}" ]]; then
            local formula="${TOOL_BREW[$id]##*/}"
            brew_to_id["$formula"]="$id"
            brew_to_id["${TOOL_BREW[$id]}"]="$id"
        fi
    done

    # 1. Check git-cloned tools in LSCRIPT_TOOLS_DIR and LSCRIPT_WORDLISTS_DIR
    local dir name behind
    for dir in "$LSCRIPT_TOOLS_DIR"/* "$LSCRIPT_WORDLISTS_DIR"/*; do
        [[ -d "$dir/.git" ]] || continue
        name="$(basename "$dir")"
        if command -v timeout >/dev/null 2>&1; then
            timeout 5 git -C "$dir" fetch --quiet 2>/dev/null || true
        else
            git -C "$dir" fetch --quiet 2>/dev/null || true
        fi
        behind="$(git -C "$dir" rev-list --count 'HEAD..@{u}' 2>/dev/null || printf '0')"
        if [[ "$behind" =~ ^[0-9]+$ ]] && (( behind > 0 )); then
            printf 'git|%s|%s commit(s) behind\n' "$name" "$behind"
        fi
    done

    # 2. Check Homebrew outdated formulas matching cataloged tools
    if [[ -n "${LSCRIPT_MOCK_BREW_OUTDATED+x}" ]]; then
        local bitem
        while IFS= read -r bitem; do
            [[ -n "$bitem" ]] || continue
            if [[ -n "${brew_to_id[$bitem]+x}" ]]; then
                printf 'brew|%s|Homebrew formula update available (%s)\n' "${brew_to_id[$bitem]}" "$bitem"
            fi
        done <<< "$LSCRIPT_MOCK_BREW_OUTDATED"
    elif command -v brew >/dev/null 2>&1; then
        local brew_out bitem
        if command -v timeout >/dev/null 2>&1; then
            brew_out="$(timeout 6 brew outdated --quiet 2>/dev/null || true)"
        else
            brew_out="$(brew outdated --quiet 2>/dev/null || true)"
        fi
        while IFS= read -r bitem; do
            [[ -n "$bitem" ]] || continue
            local bname="${bitem##*/}"
            if [[ -n "${brew_to_id[$bname]+x}" ]]; then
                printf 'brew|%s|Homebrew formula update available (%s)\n' "${brew_to_id[$bname]}" "$bname"
            fi
        done <<< "$brew_out"
    fi

    # 3. Check system package manager local cache for upgradable cataloged tools
    if [[ -n "${LSCRIPT_MOCK_PKG_OUTDATED+x}" ]]; then
        local pitem
        while IFS= read -r pitem; do
            [[ -n "$pitem" ]] || continue
            if [[ -n "${pkg_to_id[$pitem]+x}" ]]; then
                printf 'pkg|%s|System package update available (%s)\n' "${pkg_to_id[$pitem]}" "$pitem"
            fi
        done <<< "$LSCRIPT_MOCK_PKG_OUTDATED"
    else
        local pkg_out="" pitem pname
        case "$PKG_MANAGER" in
            apt)
                pkg_out="$(apt list --upgradable 2>/dev/null | awk -F/ 'NR>1 {print $1}' || true)"
                ;;
            pacman)
                pkg_out="$(pacman -Qu 2>/dev/null | awk '{print $1}' || true)"
                ;;
            dnf)
                pkg_out="$(dnf check-update --cacheonly --quiet 2>/dev/null | awk 'NF>=2 && $1 !~ /^Last/ {sub(/\.[^.]+$/, "", $1); print $1}' || true)"
                ;;
        esac
        while IFS= read -r pitem; do
            [[ -n "$pitem" ]] || continue
            pname="$pitem"
            if [[ -n "${pkg_to_id[$pname]+x}" ]]; then
                printf 'pkg|%s|%s package update available (%s)\n' "${pkg_to_id[$pname]}" "$PKG_MANAGER" "$pname"
            fi
        done <<< "$pkg_out"
    fi
}

tools_apply_single_update() {
    local backend="$1"
    local id="$2"
    tools_load_modules

    case "$backend" in
        git)
            local dir="$LSCRIPT_TOOLS_DIR/$id"
            [[ "$id" == "seclists" && -d "$LSCRIPT_WORDLISTS_DIR/seclists/.git" ]] && dir="$LSCRIPT_WORDLISTS_DIR/seclists"
            if [[ -d "$dir/.git" ]]; then
                ui_info "Updating $id via git..."
                git -C "$dir" pull --ff-only
            else
                ui_err "Git directory not found for $id."
                return 1
            fi
            ;;
        brew)
            local formula="${TOOL_BREW[$id]:-$id}"
            ui_info "Upgrading $id via Homebrew ($formula)..."
            brew upgrade "$formula"
            ;;
        pkg)
            local pkg="${TOOL_PKG[$id]:-$id}"
            ui_info "Upgrading $id via $PKG_MANAGER ($pkg)..."
            pkg_install "$pkg"
            ;;
        *)
            ui_err "Unknown update backend: $backend"
            return 1
            ;;
    esac
}

# Interactive update check shown at startup (or via 'l --check-updates')
tools_startup_update_check() {
    local force="${1:-false}"
    if [[ "$force" != "true" && "$(config_get CHECK_UPDATES_ON_START "yes")" != "yes" ]]; then
        return 0
    fi

    ui_info "Checking installed tools for updates..."
    local -a updates=()
    local line
    while IFS= read -r line; do
        [[ -n "$line" ]] && updates+=("$line")
    done < <(tools_find_outdated)

    if [[ "${#updates[@]}" -eq 0 ]]; then
        ui_ok "All detected tools are up to date."
        return 0
    fi

    ui_header "Tool Updates Available (${#updates[@]})"
    local backend id detail
    for line in "${updates[@]}"; do
        IFS='|' read -r backend id detail <<< "$line"
        printf '  %s[%-4s]%s %-16s %s\n' "$C_YELLOW" "$backend" "$C_RESET" "$id" "$detail"
    done

    printf '\n'
    local reply=""
    printf '%sUpdate tools now? ([y] all / [s] select one by one / [N] skip): %s' "$C_YELLOW" "$C_RESET"
    read -r reply
    case "${reply,,}" in
        y|yes)
            local ok_cnt=0 fail_cnt=0
            for line in "${updates[@]}"; do
                IFS='|' read -r backend id detail <<< "$line"
                if tools_apply_single_update "$backend" "$id"; then
                    ok_cnt=$((ok_cnt + 1))
                else
                    fail_cnt=$((fail_cnt + 1))
                fi
            done
            ui_info "Updates finished: ${C_GREEN}${ok_cnt} updated${C_RESET}, ${C_RED}${fail_cnt} failed${C_RESET}."
            ui_pause
            ;;
        s|select)
            for line in "${updates[@]}"; do
                IFS='|' read -r backend id detail <<< "$line"
                if ui_confirm "Update $id ($backend: $detail)?" "y"; then
                    tools_apply_single_update "$backend" "$id" || ui_warn "Failed to update $id."
                fi
            done
            ui_pause
            ;;
        *)
            ui_info "Skipped tool updates for now."
            ;;
    esac
}

tools_create_custom_module() {
    local id="$1" cat="$2" bin="$3" desc="$4" pkg="${5:-}" brew="${6:-}" pipx="${7:-}" go_pkg="${8:-}" git_repo="${9:-}" git_bin="${10:-}" priv="${11:-false}"

    if [[ ! "$id" =~ ^[a-z0-9][a-z0-9_-]*$ ]]; then
        ui_err "Invalid tool ID '$id' (use lowercase letters, digits, '-' or '_')."
        return 1
    fi

    cat="$(tools_normalize_category "$cat")"
    mkdir -p "$LSCRIPT_USER_TOOLS_DIR"
    local dest="$LSCRIPT_USER_TOOLS_DIR/${id}.conf"
    cat > "$dest" <<EOF
# Custom lscript tool module
ID=${id}
CATEGORY=${cat}
BINARY=${bin}
DESCRIPTION=${desc}
PKG=${pkg}
BREW=${brew}
PIPX=${pipx}
GO=${go_pkg}
GIT_REPO=${git_repo}
GIT_BIN=${git_bin}
PRIVILEGED=${priv}
EOF
    tools_load_modules "true"
    ui_ok "Custom tool module saved to $dest"
}

tools_add_custom_wizard() {
    ui_header "Add Custom Tool Module (~/.config/lscript/tools.d)"
    local id cat bin desc pkg brew pipx go_pkg git_repo git_bin priv="false"

    read -r -p "Tool ID (e.g. rusthound): " id
    [[ -z "$id" ]] && return 0
    read -r -p "Category (information-gathering/vulnerability/web/passwords/wireless/sniffing-spoofing/reverse-engineering/forensics/reporting/utils) [utils]: " cat
    cat="${cat:-utils}"
    read -r -p "Executable binary name [$id]: " bin
    bin="${bin:-$id}"
    read -r -p "Short description: " desc
    read -r -p "Distro package name (optional): " pkg
    read -r -p "Homebrew formula (optional): " brew
    read -r -p "pipx package (optional): " pipx
    read -r -p "Go install path (optional): " go_pkg
    read -r -p "Git repo URL (optional): " git_repo
    if [[ -n "$git_repo" ]]; then
        read -r -p "Executable inside git repo to symlink (optional): " git_bin
    fi
    if ui_confirm "Requires sudo when launched?" "n"; then
        priv="true"
    fi

    tools_create_custom_module "$id" "$cat" "$bin" "$desc" "$pkg" "$brew" "$pipx" "$go_pkg" "$git_repo" "$git_bin" "$priv"
}

tools_launch() {
    local id="$1"
    tools_load_modules
    if ! tools_exists "$id"; then
        ui_err "Unknown tool: $id"
        return 1
    fi

    local bin="${TOOL_BIN[$id]}"
    local desc="${TOOL_DESC[$id]}"
    local priv="${TOOL_PRIV[$id]:-false}"

    if ! tools_is_installed "$id"; then
        ui_warn "$id is not installed."
        if ui_confirm "Install $id now?" "y"; then
            tools_install "$id" || return 1
        else
            return 1
        fi
    fi

    ui_header "$id — $desc"
    if [[ "$id" == "seclists" ]]; then
        if [[ -d "$LSCRIPT_WORDLISTS_DIR/seclists" ]]; then
            ui_ok "SecLists location: $LSCRIPT_WORDLISTS_DIR/seclists"
            ls -la "$LSCRIPT_WORDLISTS_DIR/seclists"
        elif [[ -d "/usr/share/seclists" ]]; then
            ui_ok "SecLists location: /usr/share/seclists"
            ls -la "/usr/share/seclists"
        fi
        return 0
    fi

    case "$id" in
        wifite|airgeddon|bettercap|kismet|btop|wireshark|burpsuite|zaproxy|ghidra|autopsy|cherrytree)
            if [[ "$priv" == "true" ]]; then
                run_privileged "$bin"
            else
                "$bin"
            fi
            ;;
        *)
            local args=""
            read -r -p "Arguments for '$bin' (or press Enter for --help): " args
            if [[ -z "$args" ]]; then
                "$bin" --help 2>&1 | head -n 40
            else
                local -a arg_arr=()
                read -r -a arg_arr <<< "$args"
                if [[ "$priv" == "true" ]]; then
                    run_privileged "$bin" "${arg_arr[@]}"
                else
                    "$bin" "${arg_arr[@]}"
                fi
            fi
            ;;
    esac
}

tools_category_menu() {
    local category="$1"
    local title="$2"
    local meta
    meta="$(tools_category_metapkg "$category" 2>/dev/null || true)"
    tools_load_modules

    while true; do
        ui_clear
        ui_header "Tools — $title"
        [[ -n "$meta" ]] && ui_info "Kali metapackage: $meta"
        printf '\n'

        local -a cat_ids=()
        local id status_tag backend
        local idx=1

        for id in $(printf '%s\n' "${LSCRIPT_TOOL_IDS[@]}" | sort); do
            [[ "${TOOL_CAT[$id]}" == "$category" ]] || continue
            cat_ids+=("$id")
            if tools_is_installed "$id"; then
                status_tag="${C_GREEN}[OK]${C_RESET}"
            else
                status_tag="${C_RED}[--]${C_RESET}"
            fi
            backend="$(tools_primary_backend "$id" 2>/dev/null || printf 'n/a')"
            printf '  %s%2d)%s %-16s %s (%-4s) %s\n' \
                "$C_YELLOW" "$idx" "$C_RESET" "$id" "$status_tag" "${backend:-n/a}" "${TOOL_DESC[$id]}"
            idx=$((idx + 1))
        done

        printf '\n'
        if [[ -n "$meta" ]]; then
            printf '  %sm)%s Install metapackage (%s%s%s)\n' "$C_CYAN" "$C_RESET" "$C_YELLOW" "$meta" "$C_RESET"
        fi
        printf '  %si <num...>%s Install tool(s) one by one (e.g. i 1 or i 1 3 5)\n' "$C_CYAN" "$C_RESET"
        printf '  %sall%s Install all missing tools in section   %s<num>%s Launch tool   %s0)%s Back\n\n' \
            "$C_CYAN" "$C_RESET" "$C_YELLOW" "$C_RESET" "$C_YELLOW" "$C_RESET"

        local choice
        read -r -p "Choose: " choice
        if [[ "$choice" == "0" || "$choice" == "q" || "$choice" == "b" || -z "$choice" ]]; then
            return 0
        elif [[ "$choice" == "m" || "$choice" == "meta" ]]; then
            tools_install_metapackage "$category"
            ui_pause
        elif [[ "$choice" == "all" || "$choice" == "install-all" ]]; then
            tools_install_category_tools "$category"
            ui_pause
        elif [[ "$choice" =~ ^i[[:space:]]+([0-9[:space:]]+)$ ]]; then
            local nums_str="${BASH_REMATCH[1]}"
            local -a nums=()
            read -r -a nums <<< "$nums_str"
            local num
            for num in "${nums[@]}"; do
                if [[ "$num" =~ ^[0-9]+$ ]] && (( num >= 1 && num <= ${#cat_ids[@]} )); then
                    tools_install "${cat_ids[$((num - 1))]}"
                else
                    ui_warn "Invalid tool number: $num"
                fi
            done
            ui_pause
        elif [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= ${#cat_ids[@]} )); then
            tools_launch "${cat_ids[$((choice - 1))]}"
            ui_pause
        else
            ui_warn "Invalid choice."
            sleep 1
        fi
    done
}

tools_count_in_category() {
    local category="$1"
    local id total=0 installed=0
    for id in "${LSCRIPT_TOOL_IDS[@]}"; do
        [[ "${TOOL_CAT[$id]}" == "$category" ]] || continue
        total=$((total + 1))
        tools_is_installed "$id" && installed=$((installed + 1))
    done
    printf '%d/%d' "$installed" "$total"
}

tools_menu() {
    tools_load_modules
    while true; do
        ui_clear
        ui_header "Kali & Security Tools — ${#LSCRIPT_TOOL_IDS[@]} modules (${DISTRO_NAME} / ${PKG_MANAGER})"

        local idx=1 entry cat_key cat_title meta counts
        for entry in "${LSCRIPT_TOOL_CATEGORIES[@]}"; do
            IFS='|' read -r cat_key cat_title meta <<< "$entry"
            counts="$(tools_count_in_category "$cat_key")"
            printf '  %s%2d)%s %-36s %s[%5s]%s %s%s%s\n' \
                "$C_YELLOW" "$idx" "$C_RESET" "$cat_title" "$C_GREEN" "$counts" "$C_RESET" "$C_GRAY" "${meta:-}" "$C_RESET"
            idx=$((idx + 1))
        done

        printf '\n  %sk)%s Kali category installer   %so)%s Scan installed tools on OS\n' \
            "$C_CYAN" "$C_RESET" "$C_CYAN" "$C_RESET"
        printf '  %ss)%s Search tools              %sa)%s Add custom tool module\n' \
            "$C_CYAN" "$C_RESET" "$C_CYAN" "$C_RESET"
        printf '  %su)%s Update all tools          %s0)%s Back\n\n' \
            "$C_CYAN" "$C_RESET" "$C_YELLOW" "$C_RESET"

        local choice
        read -r -p "Choose: " choice
        case "$choice" in
            [1-9]|10|11)
                if (( choice >= 1 && choice <= ${#LSCRIPT_TOOL_CATEGORIES[@]} )); then
                    entry="${LSCRIPT_TOOL_CATEGORIES[$((choice - 1))]}"
                    IFS='|' read -r cat_key cat_title meta <<< "$entry"
                    tools_category_menu "$cat_key" "$cat_title"
                fi
                ;;
            k|kali)
                tools_kali_profiles_menu
                ;;
            o|os|installed)
                tools_scan_installed
                ui_pause
                ;;
            s|search)
                tools_search
                ui_pause
                ;;
            a|add)
                tools_add_custom_wizard
                ui_pause
                ;;
            u|update|update-tools)
                tools_update_all
                ui_pause
                ;;
            0|q|b|"") return 0 ;;
            *) ui_warn "Invalid choice."; sleep 1 ;;
        esac
    done
}
