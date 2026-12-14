#!/usr/bin/env bash
# lib/osint.sh - Dedicated OSINT & passive reconnaissance workflows

if [[ -n "${_LSCRIPT_OSINT_SH:-}" ]]; then
    return 0
fi
_LSCRIPT_OSINT_SH=1

osint_is_valid_domain() {
    local domain="$1"
    [[ "$domain" =~ ^([a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)+[a-zA-Z]{2,}$ ]]
}

osint_prompt_domain() {
    local current_target domain=""
    current_target="$(config_get ACTIVE_TARGET "")"
    if [[ -n "$current_target" ]]; then
        read -r -p "Target domain [${current_target}]: " domain
        domain="${domain:-$current_target}"
    else
        read -r -p "Target domain (e.g. example.com): " domain
    fi
    # Strip protocol and path if pasted as URL
    domain="${domain#http://}"
    domain="${domain#https://}"
    domain="${domain%%/*}"
    domain="${domain%%:*}"
    printf '%s' "$domain"
}

# Save output to active workspace recon/ folder if a workspace is active
_osint_save_output() {
    local filename="$1"
    local content="$2"
    local ws
    ws="$(config_get ACTIVE_WORKSPACE "")"
    if [[ -n "$ws" && -d "$LSCRIPT_WORKSPACES_DIR/$ws/recon" ]]; then
        local out="$LSCRIPT_WORKSPACES_DIR/$ws/recon/${filename}"
        printf '%s\n' "$content" > "$out"
        ui_ok "Saved to workspace: $out"
    fi
}

# Passive DNS + WHOIS + SPF/DMARC check
osint_domain_recon() {
    local domain="${1:-}"
    [[ -z "$domain" ]] && domain="$(osint_prompt_domain)"
    if ! osint_is_valid_domain "$domain"; then
        ui_err "Invalid domain: '$domain'"
        return 1
    fi

    ui_header "Passive Domain Recon — $domain"
    local report=""

    report+="=== DNS Records ($domain) ==="$'\n'
    if command -v dig >/dev/null 2>&1; then
        local rtype res
        for rtype in A AAAA NS MX TXT; do
            res="$(dig +short "$domain" "$rtype" 2>/dev/null || true)"
            [[ -n "$res" ]] && report+="[${rtype}]"$'\n'"${res}"$'\n'
        done
        local dmarc
        dmarc="$(dig +short "_dmarc.${domain}" TXT 2>/dev/null || true)"
        [[ -n "$dmarc" ]] && report+="[DMARC]"$'\n'"${dmarc}"$'\n'
    else
        report+="(dig not installed — install via 'l --install dig')"$'\n'
    fi

    report+=$'\n'"=== WHOIS Summary ($domain) ==="$'\n'
    if command -v whois >/dev/null 2>&1; then
        local wout
        wout="$(whois "$domain" 2>/dev/null | grep -iE '^(Domain Name|Registrar|Creation Date|Registry Expiry|Updated Date|Name Server|Registrant|Organization|Country|status):' | head -n 30 || true)"
        report+="${wout:-No summary fields returned.}"$'\n'
    else
        report+="(whois not installed — install via 'l --install whois')"$'\n'
    fi

    printf '%s\n' "$report"
    _osint_save_output "domain_${domain}_$(date +%Y%m%d_%H%M%S).txt" "$report"
}

# Certificate Transparency passive subdomain lookup via crt.sh (zero extra tools needed)
osint_crtsh_subdomains() {
    local domain="${1:-}"
    [[ -z "$domain" ]] && domain="$(osint_prompt_domain)"
    if ! osint_is_valid_domain "$domain"; then
        ui_err "Invalid domain: '$domain'"
        return 1
    fi

    if ! command -v curl >/dev/null 2>&1; then
        ui_err "curl is required."
        return 1
    fi

    ui_header "Certificate Transparency Subdomains (crt.sh) — $domain"
    ui_info "Querying https://crt.sh/?q=%25.${domain}&output=json ..."

    local body subs=""
    if ! body="$(curl -fsSL --max-time 15 "https://crt.sh/?q=%25.${domain}&output=json" 2>/dev/null)"; then
        ui_err "Failed to query crt.sh (timeout or rate-limited)."
        return 1
    fi

    if command -v jq >/dev/null 2>&1; then
        subs="$(printf '%s' "$body" | jq -r '.[].name_value' 2>/dev/null | tr '\r' '\n' | sed 's/^\*\.//' | sort -u)"
    elif command -v python3 >/dev/null 2>&1; then
        subs="$(printf '%s' "$body" | python3 -c '
import json, sys
data = json.load(sys.stdin)
names = set()
for item in data:
    for line in str(item.get("name_value", "")).splitlines():
        names.add(line.strip().lstrip("*."))
for n in sorted(names):
    if n:
        print(n)
' 2>/dev/null || true)"
    else
        ui_err "jq or python3 is required to parse crt.sh JSON."
        return 1
    fi

    if [[ -z "$subs" ]]; then
        ui_warn "No subdomains found on crt.sh for $domain."
        return 0
    fi

    local count
    count="$(printf '%s\n' "$subs" | wc -l)"
    printf '%s\n' "$subs" | head -n 60
    if (( count > 60 )); then
        ui_info "... showing 60 of ${count} unique entries."
    else
        ui_ok "Found ${count} unique hostname(s)."
    fi
    _osint_save_output "crtsh_${domain}_$(date +%Y%m%d_%H%M%S).txt" "$subs"
}

# HTTP security headers & tech fingerprint
osint_http_headers() {
    local target="${1:-}"
    if [[ -z "$target" ]]; then
        local def_t
        def_t="$(config_get ACTIVE_TARGET "")"
        if [[ -n "$def_t" ]]; then
            read -r -p "Target URL or domain [${def_t}]: " target
            target="${target:-$def_t}"
        else
            read -r -p "Target URL or domain (e.g. https://example.com): " target
        fi
    fi
    [[ -z "$target" ]] && return 0
    [[ "$target" != http://* && "$target" != https://* ]] && target="https://${target}"

    if ! command -v curl >/dev/null 2>&1; then
        ui_err "curl is required."
        return 1
    fi

    ui_header "HTTP Headers & Security Audit — $target"
    local headers
    if ! headers="$(curl -fsSIL --max-time 10 "$target" 2>/dev/null)"; then
        ui_err "Could not fetch headers from $target."
        return 1
    fi

    printf '%sRaw Response Headers:%s\n%s\n\n' "$C_BOLD" "$C_RESET" "$headers"

    printf '%sSecurity Header Checklist:%s\n' "$C_BOLD" "$C_RESET"
    local hdr
    for hdr in "Strict-Transport-Security" "Content-Security-Policy" "X-Frame-Options" "X-Content-Type-Options" "Referrer-Policy" "Permissions-Policy"; do
        if printf '%s\n' "$headers" | grep -qi "^${hdr}:"; then
            printf '  %s[OK]%s %s\n' "$C_GREEN" "$C_RESET" "$hdr"
        else
            printf '  %s[--]%s %s (missing)\n' "$C_YELLOW" "$C_RESET" "$hdr"
        fi
    done

    local safe_name
    safe_name="$(printf '%s' "$target" | sed 's|https\?://||; s|[^a-zA-Z0-9._-]|_|g')"
    _osint_save_output "headers_${safe_name}_$(date +%Y%m%d_%H%M%S).txt" "$headers"
}

# SSL/TLS certificate & SAN inspector via openssl
osint_ssl_inspect() {
    local domain="${1:-}"
    [[ -z "$domain" ]] && domain="$(osint_prompt_domain)"
    if ! osint_is_valid_domain "$domain"; then
        ui_err "Invalid domain: '$domain'"
        return 1
    fi

    if ! command -v openssl >/dev/null 2>&1; then
        ui_err "openssl is required."
        return 1
    fi

    ui_header "SSL/TLS Certificate & SAN Inspector — ${domain}:443"
    local cert_info
    cert_info="$(openssl s_client -servername "$domain" -connect "${domain}:443" </dev/null 2>/dev/null \
        | openssl x509 -noout -subject -issuer -dates -ext subjectAltName 2>/dev/null || true)"

    if [[ -z "$cert_info" ]]; then
        ui_err "Could not retrieve TLS certificate from ${domain}:443."
        return 1
    fi

    printf '%s\n' "$cert_info"
    _osint_save_output "tls_${domain}_$(date +%Y%m%d_%H%M%S).txt" "$cert_info"
}

# IP / ASN / Reverse DNS intelligence
osint_ip_intel() {
    local ip="${1:-}"
    if [[ -z "$ip" ]]; then
        local def_t
        def_t="$(config_get ACTIVE_TARGET "")"
        if [[ -n "$def_t" ]] && net_is_valid_ip "$def_t"; then
            read -r -p "Target IP [${def_t}]: " ip
            ip="${ip:-$def_t}"
        else
            read -r -p "Target IP address: " ip
        fi
    fi

    if ! net_is_valid_ip "$ip"; then
        ui_err "Invalid IP address: '$ip'"
        return 1
    fi

    ui_header "IP & ASN Intelligence — $ip"
    if command -v dig >/dev/null 2>&1; then
        local ptr
        ptr="$(dig +short -x "$ip" 2>/dev/null || true)"
        ui_info "Reverse DNS (PTR): ${ptr:-none}"
    fi

    net_geolocate_ip "$ip"

    if command -v whois >/dev/null 2>&1; then
        printf '\n%sWHOIS Network Summary:%s\n' "$C_BOLD" "$C_RESET"
        whois "$ip" 2>/dev/null | grep -iE '^(NetRange|CIDR|NetName|OrgName|Organization|Country|descr|origin|route):' | head -n 20 || true
    fi
}

osint_menu() {
    while true; do
        ui_clear
        ui_header "OSINT & Passive Reconnaissance Toolkit"
        local ws target
        ws="$(config_get ACTIVE_WORKSPACE "none")"
        target="$(config_get ACTIVE_TARGET "unset")"
        printf '  Active workspace : %s%s%s   Active target : %s%s%s\n\n' \
            "$C_CYAN" "$ws" "$C_RESET" "$C_YELLOW" "$target" "$C_RESET"

        printf '%sBuilt-in Passive Workflows (zero extra tools required):%s\n' "$C_BOLD" "$C_RESET"
        printf '  %s1)%s Domain Recon Bundle (DNS + SPF/DMARC + WHOIS)\n' "$C_YELLOW" "$C_RESET"
        printf '  %s2)%s Subdomain Discovery via crt.sh (Certificate Transparency)\n' "$C_YELLOW" "$C_RESET"
        printf '  %s3)%s HTTP Headers & Security Audit\n' "$C_YELLOW" "$C_RESET"
        printf '  %s4)%s SSL/TLS Certificate & SAN Inspector\n' "$C_YELLOW" "$C_RESET"
        printf '  %s5)%s IP / ASN / Reverse DNS Intelligence\n\n' "$C_YELLOW" "$C_RESET"

        printf '%sDedicated OSINT Tools (install / launch):%s\n' "$C_BOLD" "$C_RESET"
        printf '  %s6)%s subfinder     (passive subdomain discovery)\n' "$C_YELLOW" "$C_RESET"
        printf '  %s7)%s theHarvester  (emails, hosts & subdomains)\n' "$C_YELLOW" "$C_RESET"
        printf '  %s8)%s sherlock      (username lookup across public platforms)\n' "$C_YELLOW" "$C_RESET"
        printf '  %s9)%s holehe        (email registration lookup)\n' "$C_YELLOW" "$C_RESET"
        printf '  %st)%s Open full OSINT tools catalog (14 modules)\n' "$C_CYAN" "$C_RESET"
        printf '  %s0)%s Back\n\n' "$C_YELLOW" "$C_RESET"

        local choice
        read -r -p "Choose: " choice
        case "$choice" in
            1) osint_domain_recon; ui_pause ;;
            2) osint_crtsh_subdomains; ui_pause ;;
            3) osint_http_headers; ui_pause ;;
            4) osint_ssl_inspect; ui_pause ;;
            5) osint_ip_intel; ui_pause ;;
            6) tools_launch "subfinder"; ui_pause ;;
            7) tools_launch "theharvester"; ui_pause ;;
            8) tools_launch "sherlock"; ui_pause ;;
            9) tools_launch "holehe"; ui_pause ;;
            t) tools_category_menu "osint" "OSINT & Passive Reconnaissance" ;;
            0|q|b|"") return 0 ;;
            *) ui_warn "Invalid choice."; sleep 1 ;;
        esac
    done
}
