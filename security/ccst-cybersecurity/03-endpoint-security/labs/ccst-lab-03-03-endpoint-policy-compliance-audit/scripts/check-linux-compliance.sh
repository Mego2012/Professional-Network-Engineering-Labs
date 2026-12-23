#!/usr/bin/env bash
# check-linux-compliance.sh - read-only check of an Ubuntu server against the lab endpoint standard (lab 03-03).
# Usage: sudo bash check-linux-compliance.sh [backup-dir]
# Prints PASS/FAIL per policy item; exit code = number of failures (0 = compliant).
set -uo pipefail

BACKUP_DIR="${1:-/var/backups/practice}"
fails=0
result() { # id check pass(0/1) evidence
  local status=PASS
  if [[ "$3" -ne 0 ]]; then status=FAIL; fails=$((fails + 1)); fi
  printf '%-6s %-44s %-4s %s\n' "$1" "$2" "$status" "$4"
}

# EP-01 anti-malware signatures (ClamAV) no older than 2 days
db=$(find /var/lib/clamav -maxdepth 1 -name '*.c[lv]d' -printf '%T@ %p\n' 2>/dev/null | sort -nr | head -1 | cut -d' ' -f2)
if [[ -n "$db" ]]; then
  age=$(( ( $(date +%s) - $(stat -c %Y "$db") ) / 86400 ))
  rc=0; [[ $age -le 2 ]] || rc=1
  result EP-01 "ClamAV signatures <= 2 days" "$rc" "newest=$db age_days=$age"
else
  result EP-01 "ClamAV signatures <= 2 days" 1 "ClamAV database not found"
fi

# EP-02 firewall
st=$(ufw status verbose 2>/dev/null)
rc=0; echo "$st" | grep -q "Status: active" && echo "$st" | grep -q "deny (incoming)" || rc=1
result EP-02 "ufw active, default deny incoming" "$rc" "$(echo "$st" | head -3 | tr '\n' ' ')"

# EP-03 administrators (sudo group) only the approved admin account
members=$(getent group sudo | cut -d: -f4)
rc=0; [[ "$members" == "labadmin" ]] || rc=1
result EP-03 "sudo group = labadmin only" "$rc" "sudo members: ${members:-none}"
nopass=$(grep -rhs "NOPASSWD" /etc/sudoers /etc/sudoers.d/ | grep -v '^#' || true)
rc=0; [[ -z "$nopass" ]] || rc=1
result EP-03 "no NOPASSWD sudo rules" "$rc" "${nopass:-none}"

# EP-05 pending security updates
sec=$(apt list --upgradable 2>/dev/null | grep -c -- "-security" || true)
rc=0; [[ "$sec" -eq 0 ]] || rc=1
result EP-05 "no pending security updates" "$rc" "pending_security=$sec"
auto=$(apt-config dump APT::Periodic::Unattended-Upgrade | grep -o '"[0-9]*"' | tr -d '"')
rc=0; [[ "${auto:-0}" -ge 1 ]] || rc=1
result EP-05 "unattended-upgrades enabled" "$rc" "APT::Periodic::Unattended-Upgrade=${auto:-unset}"

# EP-06 world-writable files in data and system paths
ww=$(find /srv /etc -xdev -type f -perm -0002 2>/dev/null | head -5)
rc=0; [[ -z "$ww" ]] || rc=1
result EP-06 "no world-writable files in /srv, /etc" "$rc" "${ww:-none}"

# EP-07 backup age
latest=$(find "$BACKUP_DIR" -maxdepth 1 -type f -name '*.tar.gz' -printf '%T@ %p\n' 2>/dev/null | sort -nr | head -1)
if [[ -n "$latest" ]]; then
  hours=$(( ( $(date +%s) - ${latest%%.*} ) / 3600 ))
  rc=0; [[ $hours -le 26 ]] || rc=1
  result EP-07 "last backup <= 26 h old" "$rc" "file=${latest#* } age_hours=$hours"
else
  result EP-07 "last backup <= 26 h old" 1 "no backup in $BACKUP_DIR"
fi

echo "Failures: $fails"
exit "$fails"
