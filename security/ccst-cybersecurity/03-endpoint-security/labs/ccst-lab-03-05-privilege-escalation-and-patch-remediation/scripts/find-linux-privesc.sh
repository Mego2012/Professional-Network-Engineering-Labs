#!/usr/bin/env bash
# find-linux-privesc.sh - read-only enumeration of common Linux privilege-escalation paths (lab 03-05).
# Run as the low-privileged user first, then with sudo to see the full picture.
set -uo pipefail

section() { printf '\n== %s ==\n' "$1"; }

section "Identity"
id

section "sudo rights of the current user (sudo -l -n)"
sudo -l -n 2>&1 | sed 's/^/  /'

section "SUID/SGID files outside the usual package locations"
find / -xdev \( -perm -4000 -o -perm -2000 \) -type f 2>/dev/null | while read -r f; do
  if dpkg -S "$f" >/dev/null 2>&1; then owner=package; else owner="NOT FROM A PACKAGE"; fi
  printf '  %-45s %s\n' "$f" "$owner"
done

section "Cron jobs and the permissions of the programs they run"
for f in /etc/crontab /etc/cron.d/*; do
  [[ -f "$f" ]] || continue
  grep -Ev '^\s*(#|$|[A-Z_]+=)' "$f" | while read -r line; do
    for word in $line; do
      if [[ "$word" == /* && -f "$word" ]]; then
        printf '  %-28s %s\n' "$(stat -c '%A %U' "$word")" "$word (from $f)"
      fi
    done
  done
done

section "World-writable files in system paths"
find /etc /usr/local /opt -xdev -type f -perm -0002 2>/dev/null | sed 's/^/  /'

section "Writable directories in root's PATH"
for d in /usr/local/sbin /usr/local/bin /usr/sbin /usr/bin /sbin /bin; do
  [[ -w "$d" ]] && echo "  writable by $(id -un): $d"
done

section "Held packages and pending upgrades"
apt-mark showhold | sed 's/^/  held: /'
apt list --upgradable 2>/dev/null | tail -n +2 | sed 's/^/  /'

section "Kernel"
uname -r
