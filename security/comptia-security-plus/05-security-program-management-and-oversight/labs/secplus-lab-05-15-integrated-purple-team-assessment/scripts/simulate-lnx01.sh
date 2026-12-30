#!/usr/bin/env bash
# Benign ATT&CK simulations for lab 05-15 — run ONLY on the lab-owned target LNX01 (10.0.150.31), as root,
# inside the authorised window. Every action is reversible with: sudo ./simulate-lnx01.sh cleanup
# Usage: sudo ./simulate-lnx01.sh {T05|T06|T07|all|cleanup}
set -euo pipefail

TARGET_IP="10.0.150.31"
if ! grep -q " ${TARGET_IP}/" <<<"$(ip -4 -o addr show)"; then
  echo "Refusing to run: this host is not the lab target ${TARGET_IP}." >&2
  exit 2
fi
[[ $(id -u) -eq 0 ]] || { echo "Run as root (sudo)." >&2; exit 2; }

log() { printf '%s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*" | tee -a /root/pt-2027-02-test-log.txt; }

t05() { log "T05 T1136.001 create local account pt_backdoor (locked, no password)"
        id pt_backdoor >/dev/null 2>&1 || useradd -M -s /usr/sbin/nologin pt_backdoor
        passwd -l pt_backdoor >/dev/null; }
t06() { log "T06 T1053.003 cron job writing the date to /tmp/pt-cron.txt"
        echo '* * * * * root date -u >> /tmp/pt-cron.txt' > /etc/cron.d/pt-2027-02; }
t07() { log "T07 T1087.001 local account discovery"
        getent passwd | cut -d: -f1 | wc -l; }
cleanup() { log "cleanup"
        rm -f /etc/cron.d/pt-2027-02 /tmp/pt-cron.txt
        if id pt_backdoor >/dev/null 2>&1; then userdel pt_backdoor; fi
        echo "Cleanup done; keep /root/pt-2027-02-test-log.txt as evidence."; }

case "${1:-}" in
  T05) t05 ;;
  T06) t06 ;;
  T07) t07 ;;
  all) t05; sleep 900; t06; sleep 900; t07 ;;
  cleanup) cleanup ;;
  *) echo "Usage: $0 {T05|T06|T07|all|cleanup}" >&2; exit 1 ;;
esac
