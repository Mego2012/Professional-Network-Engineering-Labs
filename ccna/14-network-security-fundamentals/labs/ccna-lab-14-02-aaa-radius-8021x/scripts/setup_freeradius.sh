#!/usr/bin/env bash
# setup_freeradius.sh - configure FreeRADIUS 3.x on SRV-RADIUS for ccna-lab-14-02-aaa-radius-8021x
#
# SYNOPSIS
#   sudo ./setup_freeradius.sh [--dry-run] [--help]
#
# DESCRIPTION
#   Installs FreeRADIUS (Ubuntu 22.04/24.04), registers R1 (10.0.99.1) and SW1 (10.0.99.2)
#   as RADIUS clients and creates three lab users:
#     netadmin  - device login, privilege 15 (Cisco-AVPair shell:priv-lvl=15)
#     helpdesk  - device login, privilege 1
#     alice     - 802.1X user for PC1 (PEAP-MSCHAPv2)
#   The shared secret and the passwords are read interactively (never stored in this
#   repository and never passed on the command line). Existing files are backed up with
#   a .bak-<timestamp> suffix before they are changed.
#
# OPTIONS
#   --dry-run   print what would be changed, change nothing
#   --help      show this help
#
# NOTES
#   Lab use only. Static review - not executed against a live system by the authors.
set -euo pipefail

DRY_RUN=0
RADDB=/etc/freeradius/3.0
USERS_FILE="$RADDB/mods-config/files/authorize"
STAMP=$(date +%Y%m%d%H%M%S)

usage() { sed -n '2,24p' "$0" | sed 's/^# \{0,1\}//'; }

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    --help|-h) usage; exit 0 ;;
    *) echo "Unknown option: $arg" >&2; usage; exit 2 ;;
  esac
done

run() {
  if [[ $DRY_RUN -eq 1 ]]; then
    echo "[dry-run] $*"
  else
    "$@"
  fi
}

if [[ $DRY_RUN -eq 0 && $EUID -ne 0 ]]; then
  echo "Run as root (sudo) or use --dry-run." >&2
  exit 1
fi

read_secret() {
  # $1 = prompt, result in REPLY_SECRET; asks twice and refuses empty values
  local a b
  while true; do
    read -rs -p "$1: " a; echo
    read -rs -p "Repeat: " b; echo
    if [[ -n "$a" && "$a" == "$b" ]]; then REPLY_SECRET="$a"; return; fi
    echo "Values empty or different - try again." >&2
  done
}

if [[ $DRY_RUN -eq 1 ]]; then
  RADIUS_KEY="<shared-secret>"; PW_NETADMIN="<password>"; PW_HELPDESK="<password>"; PW_ALICE="<password>"
else
  read_secret "RADIUS shared secret (must match 'key' on R1 and SW1)"; RADIUS_KEY=$REPLY_SECRET
  read_secret "Password for netadmin"; PW_NETADMIN=$REPLY_SECRET
  read_secret "Password for helpdesk"; PW_HELPDESK=$REPLY_SECRET
  read_secret "Password for alice (802.1X)"; PW_ALICE=$REPLY_SECRET
fi

run apt-get install -y freeradius freeradius-utils

for f in "$RADDB/clients.conf" "$USERS_FILE"; do
  [[ -f "$f" ]] && run cp -p "$f" "$f.bak-$STAMP"
done

CLIENTS_BLOCK=$(cat <<CONF

# --- ccna-lab-14-02 clients (added $STAMP) ---
client R1 {
    ipaddr = 10.0.99.1
    secret = $RADIUS_KEY
    shortname = R1
}
client SW1 {
    ipaddr = 10.0.99.2
    secret = $RADIUS_KEY
    shortname = SW1
}
CONF
)

USERS_BLOCK=$(cat <<CONF
# --- ccna-lab-14-02 users (added $STAMP) ---
netadmin Cleartext-Password := "$PW_NETADMIN"
         Service-Type = NAS-Prompt-User,
         Cisco-AVPair = "shell:priv-lvl=15"

helpdesk Cleartext-Password := "$PW_HELPDESK"
         Service-Type = NAS-Prompt-User,
         Cisco-AVPair = "shell:priv-lvl=1"

alice    Cleartext-Password := "$PW_ALICE"

CONF
)

if [[ $DRY_RUN -eq 1 ]]; then
  echo "[dry-run] append to $RADDB/clients.conf:"; echo "$CLIENTS_BLOCK"
  echo "[dry-run] prepend to $USERS_FILE:"; echo "$USERS_BLOCK"
else
  printf '%s\n' "$CLIENTS_BLOCK" >> "$RADDB/clients.conf"
  tmp=$(mktemp)
  { printf '%s\n' "$USERS_BLOCK"; cat "$USERS_FILE"; } > "$tmp"
  install -m 0640 -o freerad -g freerad "$tmp" "$USERS_FILE"
  rm -f "$tmp"
  chmod 0640 "$RADDB/clients.conf"
fi
unset RADIUS_KEY PW_NETADMIN PW_HELPDESK PW_ALICE

run freeradius -CX
run systemctl restart freeradius
echo "Done. Debug interactively with: sudo systemctl stop freeradius && sudo freeradius -X"
