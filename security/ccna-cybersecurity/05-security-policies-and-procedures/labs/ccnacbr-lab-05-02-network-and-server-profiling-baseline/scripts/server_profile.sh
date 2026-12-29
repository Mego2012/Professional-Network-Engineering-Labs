#!/usr/bin/env bash
# Lab 05-02: collect a diff-friendly server profile on Linux (CCNA Cybersecurity 5.8).
# Sections: listening ports, logged-in users and service accounts, running processes,
# running/scheduled tasks, installed applications. Read-only; run with sudo for full detail.
#   sudo bash scripts/server_profile.sh > profile-$(hostname)-$(date -u +%Y%m%d).txt
set -euo pipefail
export LC_ALL=C

section() { printf '\n### %s\n' "$1"; }

printf '# server profile host=%s collected_utc=%s kernel=%s\n' \
  "$(hostname)" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(uname -r)"

section "listening-ports (proto local-address:port process)"
if command -v ss >/dev/null; then
  ss -H -tulpn | awk '{print $1, $5, $7}' | sed -E 's/pid=[0-9]+,//g; s/,fd=[0-9]+//g' | sort -u
else
  echo "ss not installed (iproute2)"
fi

section "logged-in-users (user tty from)"
who | awk '{print $1, $2, $5}' | sort -u

section "service-accounts (uid<1000 or nologin shell, with a running process)"
ps -eo user= | sort -u | while read -r u; do
  shell=$(getent passwd "$u" | cut -d: -f7 || true)
  uid=$(id -u "$u" 2>/dev/null || echo "?")
  echo "$u uid=$uid shell=${shell:-unknown}"
done

section "interactive-accounts (login shell)"
getent passwd | awk -F: '$7 !~ /(nologin|false|sync|shutdown|halt)$/ {print $1, "uid="$3, $7}' | sort

section "running-processes (user command, deduplicated)"
ps -eo user=,comm= | sort -u

section "running-tasks: systemd services"
systemctl list-units --type=service --state=running --no-legend --plain 2>/dev/null | awk '{print $1}' | sort || true

section "running-tasks: timers"
systemctl list-timers --all --no-legend --plain 2>/dev/null | awk '{print $(NF-1), $NF}' | sort -u || true

section "running-tasks: cron"
{ cat /etc/crontab /etc/cron.d/* 2>/dev/null | grep -Ev '^\s*(#|$|SHELL|PATH|MAILTO)' || true; } | sort
cut -d: -f1 /etc/passwd | while read -r u; do
  crontab -l -u "$u" 2>/dev/null | grep -Ev '^\s*(#|$)' | sed "s/^/$u: /" || true
done

section "applications (dpkg or rpm, name version)"
if command -v dpkg-query >/dev/null; then
  dpkg-query -W -f='${Package} ${Version}\n' | sort
elif command -v rpm >/dev/null; then
  rpm -qa --qf '%{NAME} %{VERSION}-%{RELEASE}\n' | sort
fi
