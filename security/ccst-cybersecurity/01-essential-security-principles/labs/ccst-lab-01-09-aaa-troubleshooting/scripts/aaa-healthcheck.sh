#!/usr/bin/env bash
# Read-only AAA health check for AAA1. Prints PASS/FAIL/INFO per check; changes nothing.
#   sudo ./aaa-healthcheck.sh [nas-ip] [lockout-user]
set -u
nas="${1:-10.10.99.1}"
user="${2:-carol}"
pass() { printf 'PASS  %s\n' "$*"; }
fail() { printf 'FAIL  %s\n' "$*"; }
info() { printf 'INFO  %s\n' "$*"; }

if systemctl is-active --quiet freeradius; then pass "freeradius service running"; else fail "freeradius service not running"; fi

if freeradius -XC > /tmp/aaa-hc-config.txt 2>&1; then pass "freeradius configuration parses (freeradius -XC)"
else fail "freeradius configuration error: $(grep -m1 -i error /tmp/aaa-hc-config.txt)"; fi

for port in 1812 1813; do
  if grep -q ":${port} " <<< "$(ss -ulpn)"; then pass "listening on UDP ${port}"; else fail "not listening on UDP ${port}"; fi
done

ufw_out="$(command -v ufw > /dev/null && ufw status)"
if grep -q "Status: active" <<< "${ufw_out}"; then
  for port in 1812 1813; do
    if grep -qE "^${port}/udp +ALLOW" <<< "${ufw_out}"; then pass "ufw allows UDP ${port}"
    else fail "ufw active but UDP ${port} not allowed"; fi
  done
fi

if grep -Eq "^[[:space:]]*ipaddr[[:space:]]*=[[:space:]]*${nas//./\\.}[[:space:]]*$" /etc/freeradius/3.0/clients.conf; then
  pass "RADIUS client ${nas} defined in clients.conf"
else
  fail "no client block with ipaddr = ${nas} in clients.conf"
fi

latest="$(find "/var/log/freeradius/radacct/${nas}" -name 'detail-*' -printf '%T@ %p\n' 2>/dev/null | sort -n | tail -1 | cut -d' ' -f2-)"
if [[ -n "${latest}" ]]; then
  age=$(( $(date +%s) - $(stat -c %Y "${latest}") ))
  info "latest accounting file ${latest} modified ${age} s ago"
  info "Start records in that file: $(grep -c "Acct-Status-Type = Start" "${latest}")"
else
  fail "no accounting records from ${nas}"
fi

if [[ "$(timedatectl show -p NTPSynchronized --value)" == "yes" ]]; then pass "clock NTP-synchronised"
else fail "clock not NTP-synchronised (TOTP and log timelines depend on it)"; fi

grep -E "^[[:space:]]*(deny|unlock_time)[[:space:]]*=" /etc/security/faillock.conf | while read -r line; do info "faillock.conf: ${line}"; done
failures="$(faillock --user "${user}" 2>/dev/null | grep -c ' V$' || true)"
info "${user}: ${failures} valid failure records in faillock"
grep -E "sshd.*Failed password for ${user} " /var/log/auth.log 2>/dev/null | awk '{print $NF, $(NF-3)}' | sort | uniq -c | sort -rn | head -3 \
  | while read -r n rest; do info "failed SSH logins for ${user}: ${n} from ${rest}"; done
