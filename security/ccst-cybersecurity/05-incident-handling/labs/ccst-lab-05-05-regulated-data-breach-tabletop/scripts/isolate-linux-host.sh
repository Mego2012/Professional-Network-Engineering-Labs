#!/usr/bin/env bash
# isolate-linux-host.sh - network-isolate a Linux host with nftables, keeping SSH from one IR address (lab 05-05).
# Usage: sudo bash isolate-linux-host.sh isolate 10.0.110.50
#        sudo bash isolate-linux-host.sh release
set -euo pipefail
action="${1:?isolate|release}"
case "$action" in
  isolate)
    ir="${2:?IR workstation address}"
    nft -f - <<NFT
table inet ir_isolation {
  chain input  { type filter hook input  priority -10; policy drop;
    iif "lo" accept; ct state established,related accept; ip saddr $ir accept; }
  chain output { type filter hook output priority -10; policy drop;
    oif "lo" accept; ct state established,related accept; ip daddr $ir accept; }
}
NFT
    logger -p auth.notice "IR isolation applied, allowed $ir"
    echo "$(date -u +%FT%TZ) isolated; only $ir allowed" ;;
  release)
    nft delete table inet ir_isolation
    logger -p auth.notice "IR isolation released"
    echo "$(date -u +%FT%TZ) released" ;;
  *) echo "usage: $0 isolate <ip> | release" >&2; exit 2 ;;
esac
