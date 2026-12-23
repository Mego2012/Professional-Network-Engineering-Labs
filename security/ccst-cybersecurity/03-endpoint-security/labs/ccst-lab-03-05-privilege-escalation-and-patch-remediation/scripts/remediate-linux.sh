#!/usr/bin/env bash
# remediate-linux.sh - fix the lab 03-05 Linux findings the way a change record describes them.
# Usage: sudo bash remediate-linux.sh
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "run as root" >&2; exit 1; }

# Sudo: remove the dangerous rule (grant a fixed, root-owned script instead if a business need exists)
rm -f /etc/sudoers.d/50-intern-find
visudo -c

# Cron script: owned by root, not writable by others
chown root:root /usr/local/bin/lab-backup.sh
chmod 0755 /usr/local/bin/lab-backup.sh

# SUID: remove the stray copy entirely
rm -f /usr/local/bin/lab-find-copy

# Patch: release the hold and install the update
apt-mark unhold curl
apt-get update
apt-get install --only-upgrade -y curl
echo "Remediation complete; re-run find-linux-privesc.sh and lynis to verify."
