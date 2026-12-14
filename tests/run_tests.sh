#!/usr/bin/env bash
# tests/run_tests.sh - Automated syntax and unit test suite for lscript v3

set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_TEST_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_TEST_DIR"' EXIT

TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0

pass() {
    TESTS_RUN=$((TESTS_RUN + 1))
    TESTS_PASSED=$((TESTS_PASSED + 1))
    printf '  [PASS] %s\n' "$1"
}

fail() {
    TESTS_RUN=$((TESTS_RUN + 1))
    TESTS_FAILED=$((TESTS_FAILED + 1))
    printf '  [FAIL] %s: %s\n' "$1" "${2:-assertion failed}" >&2
}

assert_eq() {
    local name="$1" expected="$2" actual="$3"
    if [[ "$expected" == "$actual" ]]; then
        pass "$name"
    else
        fail "$name" "expected '$expected', got '$actual'"
    fi
}

assert_ok() {
    local name="$1"
    shift
    if "$@" >/dev/null 2>&1; then
        pass "$name"
    else
        fail "$name" "command exited non-zero: $*"
    fi
}

assert_fail() {
    local name="$1"
    shift
    if ! "$@" >/dev/null 2>&1; then
        pass "$name"
    else
        fail "$name" "expected failure but succeeded: $*"
    fi
}

printf '=== 1. Bash syntax checks ===\n'
for script in "$REPO_ROOT/bin/l" "$REPO_ROOT/install.sh" "$REPO_ROOT/uninstall.sh" "$REPO_ROOT"/lib/*.sh "$REPO_ROOT"/tests/*.sh; do
    assert_ok "syntax: $(basename "$script")" bash -n "$script"
done

# Isolated XDG environment for library tests
export NO_COLOR=1
export LSCRIPT_HOME="$REPO_ROOT"
export LSCRIPT_CONFIG_DIR="$TMP_TEST_DIR/config"
export LSCRIPT_DATA_DIR="$TMP_TEST_DIR/data"
export LSCRIPT_CACHE_DIR="$TMP_TEST_DIR/cache"

# shellcheck source=lib/config.sh
source "$REPO_ROOT/lib/config.sh"
# shellcheck source=lib/distro.sh
source "$REPO_ROOT/lib/distro.sh"
# shellcheck source=lib/ui.sh
source "$REPO_ROOT/lib/ui.sh"
# shellcheck source=lib/network.sh
source "$REPO_ROOT/lib/network.sh"
# shellcheck source=lib/shortcuts.sh
source "$REPO_ROOT/lib/shortcuts.sh"
# shellcheck source=lib/tools.sh
source "$REPO_ROOT/lib/tools.sh"
# shellcheck source=lib/updater.sh
source "$REPO_ROOT/lib/updater.sh"

printf '\n=== 2. Config module tests ===\n'
config_init
assert_eq "version matches version.txt" "$(tr -d '[:space:]' < "$REPO_ROOT/version.txt")" "$LSCRIPT_VERSION"
assert_eq "default repo points to fork" "EdouardTeach/lscript" "$LSCRIPT_REPO"
assert_ok "config file created" test -f "$LSCRIPT_CONFIG_FILE"
assert_ok "handshakes dir created" test -d "$LSCRIPT_HANDSHAKES_DIR"

config_set LOGO_COLOR "cyan"
config_load
assert_eq "config persistence works" "cyan" "$(config_get LOGO_COLOR)"
assert_fail "rejects invalid config key" config_set "bad-key" "val"

printf '\n=== 3. Distro detection & package mapping tests ===\n'
cat > "$TMP_TEST_DIR/os-kali" <<'EOF'
PRETTY_NAME="Kali GNU/Linux Rolling"
ID=kali
ID_LIKE=debian
EOF
LSCRIPT_OS_RELEASE_FILE="$TMP_TEST_DIR/os-kali" LSCRIPT_OSTREE_MARKER="$TMP_TEST_DIR/no-ostree" detect_distro
assert_eq "detects kali family" "debian" "$DISTRO_FAMILY"
assert_eq "kali not immutable" "false" "$IS_IMMUTABLE"
assert_eq "debian tshark pkg" "tshark" "$(pkg_name_for_distro tshark debian)"
assert_eq "debian proxychains pkg" "proxychains4" "$(pkg_name_for_distro proxychains4 debian)"

cat > "$TMP_TEST_DIR/os-arch" <<'EOF'
PRETTY_NAME="Arch Linux"
ID=arch
EOF
LSCRIPT_OS_RELEASE_FILE="$TMP_TEST_DIR/os-arch" LSCRIPT_OSTREE_MARKER="$TMP_TEST_DIR/no-ostree" detect_distro
assert_eq "detects arch family" "arch" "$DISTRO_FAMILY"
assert_eq "arch tshark pkg" "wireshark-cli" "$(pkg_name_for_distro tshark arch)"
assert_eq "arch proxychains pkg" "proxychains-ng" "$(pkg_name_for_distro proxychains4 arch)"
assert_eq "arch pipx pkg" "python-pipx" "$(pkg_name_for_distro pipx arch)"

cat > "$TMP_TEST_DIR/os-bazzite" <<'EOF'
PRETTY_NAME="Bazzite 45 (Silverblue)"
ID=bazzite
ID_LIKE="fedora"
EOF
LSCRIPT_OS_RELEASE_FILE="$TMP_TEST_DIR/os-bazzite" LSCRIPT_OSTREE_MARKER="$TMP_TEST_DIR/no-ostree" detect_distro
assert_eq "detects bazzite as fedora family" "fedora" "$DISTRO_FAMILY"
assert_eq "detects bazzite as immutable" "true" "$IS_IMMUTABLE"
assert_eq "fedora iproute2 pkg" "iproute" "$(pkg_name_for_distro iproute2 fedora)"
assert_eq "fedora proxychains pkg" "proxychains-ng" "$(pkg_name_for_distro proxychains4 fedora)"

printf '\n=== 4. Network module tests ===\n'
assert_ok "valid MAC accepted" net_is_valid_mac "02:11:22:33:44:aa"
assert_fail "invalid MAC rejected" net_is_valid_mac "02:11:22:33:44:zz"
assert_ok "valid IPv4 accepted" net_is_valid_ip "192.168.1.1"
assert_fail "invalid IPv4 octet rejected" net_is_valid_ip "192.168.300.1"
assert_fail "non-IP string rejected" net_is_valid_ip "not-an-ip"

mkdir -p "$TMP_TEST_DIR/sysnet/lo" "$TMP_TEST_DIR/sysnet/eth0" "$TMP_TEST_DIR/sysnet/wlan0/wireless"
printf 'aa:bb:cc:dd:ee:ff\n' > "$TMP_TEST_DIR/sysnet/wlan0/address"
printf 'up\n' > "$TMP_TEST_DIR/sysnet/wlan0/operstate"
LSCRIPT_SYS_NET_DIR="$TMP_TEST_DIR/sysnet"
export LSCRIPT_SYS_NET_DIR
assert_eq "lists wifi interface" "wlan0" "$(net_list_wifi_interfaces)"
assert_eq "reads MAC from sysfs" "aa:bb:cc:dd:ee:ff" "$(net_get_mac wlan0)"
assert_eq "reads state from sysfs" "up" "$(net_iface_state wlan0)"
unset LSCRIPT_SYS_NET_DIR

printf '\n=== 5. Shortcuts module tests ===\n'
assert_ok "adds valid shortcut" shortcuts_add "hello" "printf 'hi-from-ks'"
assert_eq "resolves shortcut" "printf 'hi-from-ks'" "$(shortcuts_resolve hello)"
assert_eq "runs shortcut" "hi-from-ks" "$(shortcuts_run hello | tail -n 1)"
assert_fail "blocks reserved shortcut name" shortcuts_add "update" "echo bad"
assert_fail "blocks invalid shortcut name" shortcuts_add "bad name" "echo bad"
assert_ok "removes shortcut" shortcuts_remove "hello"
assert_fail "removed shortcut no longer resolves" shortcuts_resolve "hello"

printf '\n=== 6. Updater version comparison tests ===\n'
assert_ok "3.0.0 is newer than 2.1.5" version_is_newer "2.1.5" "3.0.0"
assert_ok "3.10.0 is newer than 3.2.0" version_is_newer "3.2.0" "3.10.0"
assert_fail "3.0.0 is not newer than 3.0.0" version_is_newer "3.0.0" "3.0.0"
assert_fail "2.9.9 is not newer than 3.0.0" version_is_newer "3.0.0" "2.9.9"

printf '\n=== 7. Tools catalog integrity tests ===\n'
declare -A seen_ids=()
catalog_ok="true"
for entry in "${LSCRIPT_TOOLS_CATALOG[@]}"; do
    IFS='|' read -r id cat bin pkg desc extra <<< "$entry"
    if [[ -z "$id" || -z "$cat" || -z "$bin" || -z "$pkg" || -z "$desc" || -n "${extra:-}" ]]; then
        fail "catalog format" "malformed entry: $entry"
        catalog_ok="false"
    fi
    if [[ -n "${seen_ids[$id]+x}" ]]; then
        fail "catalog unique IDs" "duplicate tool id: $id"
        catalog_ok="false"
    fi
    seen_ids["$id"]=1
done
[[ "$catalog_ok" == "true" ]] && pass "all ${#LSCRIPT_TOOLS_CATALOG[@]} catalog entries valid and unique"

printf '\n=== 8. CLI & installer/uninstaller integration tests ===\n'
assert_eq "bin/l --version" "lscript ${LSCRIPT_VERSION}" "$("$REPO_ROOT/bin/l" --version)"
assert_ok "bin/l --help" "$REPO_ROOT/bin/l" --help
assert_ok "bin/l --doctor" "$REPO_ROOT/bin/l" --doctor

FAKE_HOME="$TMP_TEST_DIR/fakehome"
mkdir -p "$FAKE_HOME"
touch "$FAKE_HOME/.bashrc" "$FAKE_HOME/.zshrc"
assert_ok "install.sh --dry-run" env HOME="$FAKE_HOME" "$REPO_ROOT/install.sh" --dry-run --yes
assert_ok "install.sh --user --yes" env HOME="$FAKE_HOME" PATH="/usr/bin:/bin" "$REPO_ROOT/install.sh" --user --yes
assert_ok "symlink created in ~/.local/bin/l" test -L "$FAKE_HOME/.local/bin/l"
assert_ok "symlinked l --version works" env HOME="$FAKE_HOME" "$FAKE_HOME/.local/bin/l" --version
assert_ok "PATH added to .bashrc" grep -Fq '.local/bin' "$FAKE_HOME/.bashrc"
assert_ok "PATH added to .zshrc" grep -Fq '.local/bin' "$FAKE_HOME/.zshrc"
assert_ok "uninstall.sh --yes --purge" env HOME="$FAKE_HOME" "$REPO_ROOT/uninstall.sh" --yes --purge
assert_fail "symlink removed after uninstall" test -e "$FAKE_HOME/.local/bin/l"
assert_fail "config removed after --purge" test -d "$FAKE_HOME/.config/lscript"

printf '\n========================================\n'
printf 'Results: %d/%d passed, %d failed\n' "$TESTS_PASSED" "$TESTS_RUN" "$TESTS_FAILED"
printf '========================================\n'

[[ "$TESTS_FAILED" -eq 0 ]]
