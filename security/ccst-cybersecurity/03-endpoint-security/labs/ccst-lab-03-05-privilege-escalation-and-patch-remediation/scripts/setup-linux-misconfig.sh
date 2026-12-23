#!/usr/bin/env bash
# setup-linux-misconfig.sh - plant privilege-escalation misconfigurations on a LAB VM (lab 03-05).
# NEVER run this on a real or shared system. Use --undo to remove everything.
# Usage: sudo bash setup-linux-misconfig.sh [--undo]
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "run as root" >&2; exit 1; }

if [[ "${1:-}" == "--undo" ]]; then
  rm -f /etc/sudoers.d/50-intern-find /etc/cron.d/lab-backup /usr/local/bin/lab-backup.sh /usr/local/bin/lab-find-copy
  echo "Lab misconfigurations removed."
  exit 0
fi

id intern >/dev/null 2>&1 || useradd -m -s /bin/bash intern

# 1. Dangerous sudo rule: find can execute commands
echo 'intern ALL=(root) NOPASSWD: /usr/bin/find' > /etc/sudoers.d/50-intern-find
chmod 440 /etc/sudoers.d/50-intern-find
visudo -c >/dev/null

# 2. Root cron job running a world-writable script
cat > /usr/local/bin/lab-backup.sh <<'SCRIPT'
#!/bin/bash
tar -czf /var/backups/home-$(date +%H).tar.gz /home 2>/dev/null
SCRIPT
chmod 777 /usr/local/bin/lab-backup.sh
echo '*/5 * * * * root /usr/local/bin/lab-backup.sh' > /etc/cron.d/lab-backup

# 3. Stray SUID copy of a binary that can run commands
cp /usr/bin/find /usr/local/bin/lab-find-copy
chmod 4755 /usr/local/bin/lab-find-copy

# 4. Hold a package so it misses updates (patch-management finding)
apt-mark hold curl >/dev/null
echo "Planted: sudo rule, writable root cron script, SUID copy, held package 'curl'."
