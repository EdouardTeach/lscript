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
# shellcheck source=lib/osint.sh
source "$REPO_ROOT/lib/osint.sh"
# shellcheck source=lib/pentest.sh
source "$REPO_ROOT/lib/pentest.sh"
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
assert_eq "debian dnsutils pkg" "dnsutils" "$(pkg_name_for_distro dnsutils debian)"
assert_eq "arch dnsutils pkg" "bind" "$(pkg_name_for_distro dnsutils arch)"
assert_eq "fedora dnsutils pkg" "bind-utils" "$(pkg_name_for_distro dnsutils fedora)"
assert_eq "debian exiftool pkg" "libimage-exiftool-perl" "$(pkg_name_for_distro exiftool debian)"
assert_eq "arch exiftool pkg" "perl-image-exiftool" "$(pkg_name_for_distro exiftool arch)"
assert_eq "fedora exiftool pkg" "perl-Image-ExifTool" "$(pkg_name_for_distro exiftool fedora)"
assert_eq "arch wireshark pkg" "wireshark-qt" "$(pkg_name_for_distro wireshark arch)"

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

printf '\n=== 7. Kali declarative modules, OS discovery & multi-source tests ===\n'
tools_load_modules "true"
if (( ${#LSCRIPT_TOOL_IDS[@]} >= 80 )); then
    pass "loaded ${#LSCRIPT_TOOL_IDS[@]} Kali-aligned declarative tool modules"
else
    fail "module count" "expected >= 80 modules, got ${#LSCRIPT_TOOL_IDS[@]}"
fi

assert_eq "alias wifi -> wireless" "wireless" "$(tools_normalize_category wifi)"
assert_eq "alias osint -> osint" "osint" "$(tools_normalize_category osint)"
assert_eq "alias recon -> information-gathering" "information-gathering" "$(tools_normalize_category recon)"
assert_eq "alias re -> reverse-engineering" "reverse-engineering" "$(tools_normalize_category re)"
assert_eq "kali metapkg for web" "kali-tools-web" "$(tools_category_metapkg web)"
assert_eq "kali metapkg for osint" "kali-tools-information-gathering" "$(tools_category_metapkg osint)"
assert_eq "kali metapkg for wifi alias" "kali-tools-wireless" "$(tools_category_metapkg wifi)"

declare -A valid_cats=()
for entry in "${LSCRIPT_TOOL_CATEGORIES[@]}"; do
    valid_cats["${entry%%|*}"]=1
done

modules_ok="true"
for id in "${LSCRIPT_TOOL_IDS[@]}"; do
    cat="${TOOL_CAT[$id]}"
    if [[ -z "${valid_cats[$cat]+x}" ]]; then
        fail "module category" "unknown category '$cat' for tool '$id'"
        modules_ok="false"
    fi
    if [[ -z "${TOOL_BIN[$id]}" || -z "${TOOL_DESC[$id]}" ]]; then
        fail "module fields" "missing bin/desc for tool '$id'"
        modules_ok="false"
    fi
    if [[ -z "${TOOL_PKG[$id]}${TOOL_BREW[$id]}${TOOL_PIPX[$id]}${TOOL_GO[$id]}${TOOL_GIT_REPO[$id]}" ]]; then
        fail "module sources" "no install source defined for tool '$id'"
        modules_ok="false"
    fi
done
[[ "$modules_ok" == "true" ]] && pass "all ${#LSCRIPT_TOOL_IDS[@]} declarative modules have valid schema and sources"

# Kali OS .desktop auto-discovery & import
FAKE_APPS="$TMP_TEST_DIR/kali-apps"
mkdir -p "$FAKE_APPS"
cat > "$FAKE_APPS/kali-sparta-demo.desktop" <<'EOF'
[Desktop Entry]
Name=Sparta Demo
Comment=Mock Kali web audit GUI
Exec=sh -c "sparta-demo"
Categories=03-webapp-analysis;
EOF
LSCRIPT_KALI_APPLICATIONS_DIR="$FAKE_APPS"
export LSCRIPT_KALI_APPLICATIONS_DIR
assert_ok "discovers extra kali .desktop tool" bash -c "source \"$REPO_ROOT/lib/config.sh\"; source \"$REPO_ROOT/lib/distro.sh\"; source \"$REPO_ROOT/lib/ui.sh\"; source \"$REPO_ROOT/lib/tools.sh\"; tools_discover_os_kali_desktop | grep -q '^sparta-demo|web|'"
assert_ok "imports discovered kali .desktop tool" tools_import_os_kali_tools
assert_ok "imported kali tool exists in catalog" tools_exists "sparta-demo"
assert_eq "imported kali tool category mapped to web" "web" "${TOOL_CAT[sparta-demo]}"
unset LSCRIPT_KALI_APPLICATIONS_DIR

# Custom user module creation & loading
assert_ok "creates custom module in tools.d" tools_create_custom_module "mycustom" "network" "mycustom" "Custom test scanner" "mycustom-pkg" "mycustom-brew" "" "" "https://example.com/mycustom.git"
assert_ok "custom module loaded" tools_exists "mycustom"
assert_eq "custom module alias normalized" "information-gathering" "${TOOL_CAT[mycustom]}"
assert_eq "custom module description" "Custom test scanner" "${TOOL_DESC[mycustom]}"

# Multi-source backend priority: standard vs immutable
IS_IMMUTABLE="false" PKG_MANAGER="apt"
assert_eq "standard distro prefers pkg" "pkg" "$(tools_primary_backend mycustom)"
IS_IMMUTABLE="true" PKG_MANAGER="rpm-ostree"
imm_backend="$(tools_primary_backend mycustom)"
if [[ "$imm_backend" == "brew" || "$imm_backend" == "git" ]]; then
    pass "immutable distro prioritizes user-space backend ($imm_backend) over rpm-ostree"
else
    fail "immutable backend priority" "expected brew or git, got '$imm_backend'"
fi

# Startup tool update detection (git behind + mocked brew/pkg + interactive apply/skip)
GIT_ORIGIN="$TMP_TEST_DIR/mock-tool-origin.git"
GIT_WORK="$TMP_TEST_DIR/mock-tool-work"
git init --bare "$GIT_ORIGIN" >/dev/null 2>&1
git clone "$GIT_ORIGIN" "$GIT_WORK" >/dev/null 2>&1
git -C "$GIT_WORK" config user.name "Test"
git -C "$GIT_WORK" config user.email "test@example.com"
printf 'v1\n' > "$GIT_WORK/tool.sh"
git -C "$GIT_WORK" add tool.sh
git -C "$GIT_WORK" commit -m "v1" >/dev/null 2>&1
git -C "$GIT_WORK" push origin HEAD >/dev/null 2>&1
git clone "$GIT_ORIGIN" "$LSCRIPT_TOOLS_DIR/mockgittool" >/dev/null 2>&1
# Advance remote by 1 commit so installed clone is behind
printf 'v2\n' > "$GIT_WORK/tool.sh"
git -C "$GIT_WORK" add tool.sh
git -C "$GIT_WORK" commit -m "v2" >/dev/null 2>&1
git -C "$GIT_WORK" push origin HEAD >/dev/null 2>&1

outdated_res="$(LSCRIPT_MOCK_BREW_OUTDATED="nmap" LSCRIPT_MOCK_PKG_OUTDATED="sqlmap" tools_find_outdated)"
assert_ok "detects outdated git tool" bash -c "printf '%s\n' \"$outdated_res\" | grep -q '^git|mockgittool|1 commit(s) behind'"
assert_ok "detects outdated brew tool" bash -c "printf '%s\n' \"$outdated_res\" | grep -q '^brew|nmap|'"
assert_ok "detects outdated pkg tool" bash -c "printf '%s\n' \"$outdated_res\" | grep -q '^pkg|sqlmap|'"

# Declining startup prompt leaves git tool untouched
printf 'n\n' | LSCRIPT_MOCK_BREW_OUTDATED="" LSCRIPT_MOCK_PKG_OUTDATED="" tools_startup_update_check "true" >/dev/null 2>&1
assert_eq "declining update keeps v1" "v1" "$(cat "$LSCRIPT_TOOLS_DIR/mockgittool/tool.sh")"

# Approving startup prompt updates git tool to v2
printf 'y\n\n' | LSCRIPT_MOCK_BREW_OUTDATED="" LSCRIPT_MOCK_PKG_OUTDATED="" tools_startup_update_check "true" >/dev/null 2>&1
assert_eq "approving update pulls v2" "v2" "$(cat "$LSCRIPT_TOOLS_DIR/mockgittool/tool.sh")"

# Setting CHECK_UPDATES_ON_START=no skips startup check
config_set CHECK_UPDATES_ON_START "no"
assert_eq "startup check disabled prints nothing" "" "$(tools_startup_update_check)"
config_set CHECK_UPDATES_ON_START "yes"

printf '\n=== 8. OSINT & Pentester helpers tests ===\n'
assert_ok "valid domain accepted" osint_is_valid_domain "sub.example.com"
assert_fail "invalid domain rejected" osint_is_valid_domain "not a domain!"

assert_ok "creates engagement workspace" pentest_workspace_init "eng-test" "10.10.10.5"
assert_eq "active workspace persisted" "eng-test" "$(config_get ACTIVE_WORKSPACE)"
assert_eq "active target persisted" "10.10.10.5" "$(config_get ACTIVE_TARGET)"
assert_ok "workspace notes.md created" test -f "$LSCRIPT_WORKSPACES_DIR/eng-test/notes/notes.md"
assert_ok "workspace scans dir created" test -d "$LSCRIPT_WORKSPACES_DIR/eng-test/scans"
assert_ok "appends timestamped note" pentest_add_note "Found open HTTPS on 8443"
assert_ok "note written to notes.md" grep -Fq "Found open HTTPS on 8443" "$LSCRIPT_WORKSPACES_DIR/eng-test/notes/notes.md"

assert_eq "base64 encode" "bHNjcmlwdA==" "$(pentest_b64_encode "lscript")"
assert_eq "base64 decode" "lscript" "$(pentest_b64_decode "bHNjcmlwdA==")"
assert_eq "url encode" "a%20b%2Fc" "$(pentest_url_encode "a b/c")"
assert_eq "url decode" "a b/c" "$(pentest_url_decode "a%20b%2Fc")"
assert_eq "hash id MD5/NTLM" "MD5 / NTLM (32 hex chars)" "$(pentest_hash_identify "5d41402abc4b2a76b9719d911017c592")"
assert_eq "hash id SHA-256" "SHA-256 (64 hex chars)" "$(pentest_hash_identify "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")"
assert_ok "cidr calculator works" bash -c "source \"$REPO_ROOT/lib/pentest.sh\"; pentest_cidr_calc '192.168.1.0/24' | grep -q 'Usable hosts : 254'"

printf '\n=== 9. CLI & installer/uninstaller integration tests ===\n'
assert_eq "bin/l --version" "lscript ${LSCRIPT_VERSION}" "$("$REPO_ROOT/bin/l" --version)"
assert_ok "bin/l --help" "$REPO_ROOT/bin/l" --help
assert_ok "bin/l --doctor" "$REPO_ROOT/bin/l" --doctor
assert_ok "bin/l --list-categories" "$REPO_ROOT/bin/l" --list-categories
assert_ok "bin/l --scan-installed" "$REPO_ROOT/bin/l" --scan-installed
assert_ok "bin/l --cidr 10.0.0.0/24" bash -c "\"$REPO_ROOT/bin/l\" --cidr 10.0.0.0/24 | grep -q '10.0.0.255'"
assert_ok "bin/l --hash-id sha1" bash -c "\"$REPO_ROOT/bin/l\" --hash-id aaf4c61ddcc5e8a2dabede0f3b482cd9aea9434d | grep -q 'SHA-1'"
assert_ok "bin/l --search nmap finds nmap" bash -c "\"$REPO_ROOT/bin/l\" --search nmap | grep -q 'nmap'"
assert_ok "bin/l --search tls finds testssl" bash -c "\"$REPO_ROOT/bin/l\" --search tls | grep -q 'testssl'"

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
