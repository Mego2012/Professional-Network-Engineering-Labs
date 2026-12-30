#!/usr/bin/env bash
# Security+ lab 01-13: just-in-time (JIT) admin rights on a Linux server - no standing privilege.
# Usage: sudo bash jit_grant.sh <user> <hours> <ticket>
# Adds <user> to group dbadmins (which has the sudo rule), logs the grant with the ticket number, and schedules
# automatic removal with a transient systemd timer. Requires the group and sudo rule from the lab README.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "run as root" >&2; exit 1; }
USER_NAME=${1:?user}; HOURS=${2:?hours}; TICKET=${3:?ticket}
[[ $HOURS =~ ^[1-8]$ ]] || { echo "hours must be 1-8" >&2; exit 2; }
id "$USER_NAME" >/dev/null
getent group dbadmins >/dev/null || { echo "group dbadmins missing" >&2; exit 2; }
gpasswd -a "$USER_NAME" dbadmins >/dev/null
logger -t jit-grant "GRANT user=$USER_NAME group=dbadmins hours=$HOURS ticket=$TICKET by=${SUDO_USER:-root}"
systemd-run --quiet --unit "jit-revoke-$USER_NAME-$(date +%s)" --on-active="${HOURS}h" \
  /bin/sh -c "gpasswd -d '$USER_NAME' dbadmins >/dev/null; pkill -HUP -u '$USER_NAME' sshd || true; logger -t jit-grant 'REVOKE user=$USER_NAME ticket=$TICKET'"
echo "granted dbadmins to $USER_NAME for ${HOURS}h (ticket $TICKET); see: systemctl list-timers 'jit-revoke-*'"
