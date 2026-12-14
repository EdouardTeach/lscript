#!/usr/bin/env bash
# lib/distro.sh - Multi-distribution detection, package mapping, and privilege helpers

if [[ -n "${_LSCRIPT_DISTRO_SH:-}" ]]; then
    return 0
fi
_LSCRIPT_DISTRO_SH=1

DISTRO_ID="unknown"
DISTRO_NAME="Unknown Linux"
DISTRO_FAMILY="unknown"
PKG_MANAGER="unknown"
IS_IMMUTABLE="false"

detect_distro() {
    local os_release="${LSCRIPT_OS_RELEASE_FILE:-/etc/os-release}"
    local id="" id_like="" pretty_name="" line key val

    DISTRO_ID="unknown"
    DISTRO_NAME="Unknown Linux"
    DISTRO_FAMILY="unknown"
    PKG_MANAGER="unknown"
    IS_IMMUTABLE="false"

    if [[ -f "$os_release" ]]; then
        while IFS= read -r line || [[ -n "$line" ]]; do
            [[ -z "$line" || "$line" == \#* ]] && continue
            if [[ "$line" == *=* ]]; then
                key="${line%%=*}"
                val="${line#*=}"
                val="${val#\"}"
                val="${val%\"}"
                val="${val#\'}"
                val="${val%\'}"
                case "$key" in
                    ID) id="${val,,}" ;;
                    ID_LIKE) id_like="${val,,}" ;;
                    PRETTY_NAME) pretty_name="$val" ;;
                esac
            fi
        done < "$os_release"
    fi

    DISTRO_ID="${id:-unknown}"
    DISTRO_NAME="${pretty_name:-$DISTRO_ID}"

    # Determine distribution family
    case "$DISTRO_ID" in
        kali|debian|ubuntu|parrot|pop|linuxmint|raspbian)
            DISTRO_FAMILY="debian"
            ;;
        arch|blackarch|manjaro|endeavouros|cachyos|garuda)
            DISTRO_FAMILY="arch"
            ;;
        fedora|rhel|centos|rocky|almalinux|bazzite|silverblue|kinoite|nobara)
            DISTRO_FAMILY="fedora"
            ;;
        *)
            if [[ "$id_like" == *debian* || "$id_like" == *ubuntu* ]]; then
                DISTRO_FAMILY="debian"
            elif [[ "$id_like" == *arch* ]]; then
                DISTRO_FAMILY="arch"
            elif [[ "$id_like" == *fedora* || "$id_like" == *rhel* ]]; then
                DISTRO_FAMILY="fedora"
            fi
            ;;
    esac

    # Detect immutable OSTree-based systems (Fedora Silverblue / Kinoite / Bazzite)
    if [[ -f "${LSCRIPT_OSTREE_MARKER:-/run/ostree-booted}" ]] || \
       [[ "$DISTRO_ID" =~ ^(bazzite|silverblue|kinoite|sericea|aurora|bluefin)$ ]]; then
        IS_IMMUTABLE="true"
    fi

    # Detect package manager
    if [[ "$IS_IMMUTABLE" == "true" ]] && command -v rpm-ostree >/dev/null 2>&1; then
        PKG_MANAGER="rpm-ostree"
    elif [[ "$DISTRO_FAMILY" == "debian" ]] && command -v apt-get >/dev/null 2>&1; then
        PKG_MANAGER="apt"
    elif [[ "$DISTRO_FAMILY" == "arch" ]] && command -v pacman >/dev/null 2>&1; then
        PKG_MANAGER="pacman"
    elif [[ "$DISTRO_FAMILY" == "fedora" ]] && command -v dnf >/dev/null 2>&1; then
        PKG_MANAGER="dnf"
    elif command -v apt-get >/dev/null 2>&1; then
        PKG_MANAGER="apt"
    elif command -v pacman >/dev/null 2>&1; then
        PKG_MANAGER="pacman"
    elif command -v dnf >/dev/null 2>&1; then
        PKG_MANAGER="dnf"
    elif command -v rpm-ostree >/dev/null 2>&1; then
        PKG_MANAGER="rpm-ostree"
    fi
}

# Run a command with root privileges if not already root
run_privileged() {
    if [[ "$EUID" -eq 0 ]]; then
        "$@"
    elif command -v sudo >/dev/null 2>&1; then
        sudo "$@"
    elif command -v doas >/dev/null 2>&1; then
        doas "$@"
    else
        printf 'Error: root privileges required to run: %s\n' "$*" >&2
        return 1
    fi
}

# Map canonical package name to distro-specific package name
pkg_name_for_distro() {
    local pkg="$1"
    local family="${2:-$DISTRO_FAMILY}"

    case "$pkg" in
        iproute2)
            case "$family" in
                fedora) printf 'iproute' ;;
                *) printf 'iproute2' ;;
            esac
            ;;
        tshark)
            case "$family" in
                arch) printf 'wireshark-cli' ;;
                fedora) printf 'wireshark-cli' ;;
                *) printf 'tshark' ;;
            esac
            ;;
        proxychains4)
            case "$family" in
                arch|fedora) printf 'proxychains-ng' ;;
                *) printf 'proxychains4' ;;
            esac
            ;;
        netdiscover)
            printf 'netdiscover'
            ;;
        theharvester)
            case "$family" in
                debian) printf 'theharvester' ;;
                *) printf 'theharvester' ;;
            esac
            ;;
        hcxdumptool)
            printf 'hcxdumptool'
            ;;
        hcxtools)
            printf 'hcxtools'
            ;;
        python3-pip)
            case "$family" in
                arch) printf 'python-pip' ;;
                *) printf 'python3-pip' ;;
            esac
            ;;
        dnsutils)
            case "$family" in
                arch) printf 'bind' ;;
                fedora) printf 'bind-utils' ;;
                *) printf 'dnsutils' ;;
            esac
            ;;
        exiftool)
            case "$family" in
                arch) printf 'perl-image-exiftool' ;;
                fedora) printf 'perl-Image-ExifTool' ;;
                *) printf 'libimage-exiftool-perl' ;;
            esac
            ;;
        wireshark)
            case "$family" in
                arch) printf 'wireshark-qt' ;;
                *) printf 'wireshark' ;;
            esac
            ;;
        pipx)
            case "$family" in
                arch) printf 'python-pipx' ;;
                *) printf 'pipx' ;;
            esac
            ;;
        *)
            printf '%s' "$pkg"
            ;;
    esac
}

pkg_update_cache() {
    case "$PKG_MANAGER" in
        apt)
            run_privileged apt-get update
            ;;
        pacman)
            run_privileged pacman -Sy
            ;;
        dnf)
            run_privileged dnf makecache
            ;;
        rpm-ostree)
            printf 'Immutable OSTree system detected; skipping traditional repo cache refresh.\n'
            ;;
        *)
            printf 'Unsupported package manager: %s\n' "$PKG_MANAGER" >&2
            return 1
            ;;
    esac
}

pkg_install() {
    local raw_pkg mapped
    local -a pkgs=()

    for raw_pkg in "$@"; do
        mapped="$(pkg_name_for_distro "$raw_pkg")"
        pkgs+=("$mapped")
    done

    if [[ "${#pkgs[@]}" -eq 0 ]]; then
        return 0
    fi

    case "$PKG_MANAGER" in
        apt)
            run_privileged apt-get install -y "${pkgs[@]}"
            ;;
        pacman)
            run_privileged pacman -S --needed --noconfirm "${pkgs[@]}"
            ;;
        dnf)
            run_privileged dnf install -y "${pkgs[@]}"
            ;;
        rpm-ostree)
            printf 'Immutable system (%s) detected.\n' "$DISTRO_NAME"
            if command -v brew >/dev/null 2>&1; then
                printf 'Tip: You can install CLI tools with Homebrew (brew install %s),\n' "${pkgs[*]}"
                printf '     use a distrobox/toolbox container, or layer packages via rpm-ostree.\n'
            else
                printf 'Tip: On immutable Fedora/Bazzite, use a distrobox/toolbox container or layer via rpm-ostree.\n'
            fi
            read -r -p "Layer via 'rpm-ostree install ${pkgs[*]}' (requires reboot)? [y/N]: " ans
            if [[ "${ans,,}" == "y" || "${ans,,}" == "yes" ]]; then
                run_privileged rpm-ostree install "${pkgs[@]}"
            else
                return 1
            fi
            ;;
        *)
            printf 'No supported package manager found for: %s\n' "${pkgs[*]}" >&2
            return 1
            ;;
    esac
}

pkg_has_cmd() {
    command -v "$1" >/dev/null 2>&1
}
