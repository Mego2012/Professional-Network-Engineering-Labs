#!/usr/bin/env bash
# kscl-health-check.sh - read-only checks for a Kaspersky Security Center Linux 16.x host.
#
# Lab: ksc-lab-01-03-ksc-linux-deployment-fault-hunt. Validation status: static review.
# Prints one line per check: OK / WARN / FAIL. Exit code = number of FAIL lines (max 125).
# Checks: FQDN forward/reverse DNS, /etc/hosts loopback mapping, time sync, KSC services,
# DBMS service and port, listening KSC ports, host firewall rules for 13000/8080, free space.
# Service names follow the KSC Linux 16.x installation article (klnagent_srv, kladminserver_srv,
# klactprx_srv, klwebsrv_srv, kliam_srv); verify them for your exact version.
#
# Usage: sudo ./kscl-health-check.sh [-f FQDN] [-d postgresql|mariadb] [-p DB_PORT]
set -u

FQDN="$(hostname -f 2>/dev/null || hostname)"
DBMS="postgresql"
DB_PORT=""
FAILS=0

usage() {
    echo "Usage: $0 [-f FQDN] [-d postgresql|mariadb] [-p DB_PORT]" >&2
    exit 2
}

while getopts ":f:d:p:h" opt; do
    case "$opt" in
        f) FQDN="$OPTARG" ;;
        d) DBMS="$OPTARG" ;;
        p) DB_PORT="$OPTARG" ;;
        *) usage ;;
    esac
done

case "$DBMS" in
    postgresql) DB_SERVICE="postgresql"; DB_PORT="${DB_PORT:-5432}" ;;
    mariadb) DB_SERVICE="mariadb"; DB_PORT="${DB_PORT:-3306}" ;;
    *) usage ;;
esac

report() {
    # report STATUS CHECK DETAIL
    printf '%-5s %-28s %s\n' "$1" "$2" "$3"
    if [ "$1" = "FAIL" ]; then
        FAILS=$((FAILS + 1))
    fi
}

# --- Name resolution -------------------------------------------------------
addr="$(getent ahostsv4 "$FQDN" | awk 'NR==1 {print $1}')"
if [ -z "$addr" ]; then
    report FAIL "dns-forward" "$FQDN does not resolve"
elif [[ "$addr" == 127.* ]]; then
    report FAIL "dns-forward" "$FQDN resolves to loopback $addr (check /etc/hosts)"
else
    report OK "dns-forward" "$FQDN -> $addr"
    ptr="$(getent hosts "$addr" | awk '{print $2}')"
    if [ "${ptr,,}" = "${FQDN,,}" ]; then
        report OK "dns-reverse" "$addr -> $ptr"
    else
        report WARN "dns-reverse" "$addr -> ${ptr:-no PTR} (expected $FQDN)"
    fi
fi

if grep -Eq "^127\.[0-9.]+[[:space:]].*\b${FQDN%%.*}\b" /etc/hosts; then
    report WARN "etc-hosts" "/etc/hosts maps the host name to a loopback address"
else
    report OK "etc-hosts" "no loopback mapping for ${FQDN%%.*}"
fi

# --- Time ----------------------------------------------------------------------
if command -v timedatectl >/dev/null 2>&1; then
    if timedatectl show -p NTPSynchronized --value 2>/dev/null | grep -qx yes; then
        report OK "time-sync" "NTP synchronized"
    else
        report WARN "time-sync" "clock not synchronized (TLS and event times depend on it)"
    fi
fi

# --- Services ------------------------------------------------------------------
for svc in "$DB_SERVICE" kladminserver_srv klnagent_srv klactprx_srv klwebsrv_srv kliam_srv; do
    state="$(systemctl is-active "$svc" 2>/dev/null)"
    if [ "$state" = "active" ]; then
        report OK "service:$svc" "active"
    elif systemctl cat "$svc.service" >/dev/null 2>&1; then
        report FAIL "service:$svc" "${state:-unknown}"
    else
        report WARN "service:$svc" "unit not found (name differs in your version?)"
    fi
done

# --- Listening ports -------------------------------------------------------------
check_listen() {
    # check_listen PORT LABEL
    if ss -Hltn "sport = :$1" | grep -q .; then
        report OK "listen:tcp/$1" "$2"
    else
        report FAIL "listen:tcp/$1" "$2 not listening"
    fi
}
check_listen "$DB_PORT" "DBMS"
check_listen 13000 "Network Agents and secondary servers (TLS)"
check_listen 13299 "Web Console / OpenAPI"
check_listen 8080 "Web Console (browser)"

# --- Host firewall -----------------------------------------------------------------
if command -v ufw >/dev/null 2>&1 && ufw status 2>/dev/null | grep -q "Status: active"; then
    rules="$(ufw status 2>/dev/null)"
    for port in 13000/tcp 8080/tcp; do
        if echo "$rules" | grep -E "^${port}[[:space:]]" | grep -q DENY; then
            report FAIL "ufw:$port" "explicit DENY rule"
        elif echo "$rules" | grep -E "^${port}[[:space:]]" | grep -q ALLOW; then
            report OK "ufw:$port" "allowed"
        else
            report WARN "ufw:$port" "no rule (default policy applies)"
        fi
    done
else
    report WARN "firewall" "ufw not active; check nftables/firewalld rules manually (nft list ruleset)"
fi

# --- Disk space ------------------------------------------------------------------------
for path in /var/opt/kaspersky /var/lib/postgresql /var/lib/mysql; do
    [ -d "$path" ] || continue
    use="$(df -P "$path" | awk 'NR==2 {gsub("%", "", $5); print $5}')"
    if [ "$use" -ge 90 ]; then
        report FAIL "disk:$path" "${use}% used"
    elif [ "$use" -ge 80 ]; then
        report WARN "disk:$path" "${use}% used"
    else
        report OK "disk:$path" "${use}% used"
    fi
done

[ "$FAILS" -gt 125 ] && FAILS=125
exit "$FAILS"
