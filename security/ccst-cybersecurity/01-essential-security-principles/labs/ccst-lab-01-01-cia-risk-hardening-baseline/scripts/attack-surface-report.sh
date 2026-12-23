#!/usr/bin/env bash
# Collect a small attack-surface snapshot of a Linux host (run on the lab server SRV1 with sudo).
# Usage: sudo ./attack-surface-report.sh before|after
set -euo pipefail

label="${1:-snapshot}"
out="attack-surface-${label}-$(hostname)-$(date +%Y%m%d-%H%M%S).txt"

{
  echo "== Host: $(hostname)   Label: ${label}   Date: $(date -Is)"
  echo "== OS"
  grep -E '^(NAME|VERSION)=' /etc/os-release
  echo "== Listening sockets (ss -tulpn)"
  ss -tulpn
  echo "== Enabled services"
  systemctl list-unit-files --type=service --state=enabled --no-legend | awk '{print $1}'
  echo "== Accounts with a login shell"
  awk -F: '$7 !~ /(nologin|false)$/ {print $1" uid="$3" shell="$7}' /etc/passwd
  echo "== Members of sudo group"
  getent group sudo || true
  echo "== SSH effective settings (subset)"
  sshd -T 2>/dev/null | grep -Ei '^(permitrootlogin|passwordauthentication|pubkeyauthentication|x11forwarding|maxauthtries) ' || echo "sshd not installed"
  echo "== Host firewall"
  if command -v ufw >/dev/null 2>&1; then ufw status verbose; else echo "ufw not installed"; fi
  echo "== Pending upgrades (count)"
  apt list --upgradable 2>/dev/null | grep -vc '^Listing' || true
} > "${out}"

echo "Report written to ${out}"
