#!/usr/bin/env bash
# WEB-EXT (192.0.2.80) - nginx with a 5 MB test file, unbound for lab names, and a host firewall that drops
# ICMP "fragmentation needed" (common on real servers) - this is what makes a missing MSS clamp hurt.
set -euo pipefail
apt-get install -y nginx unbound
head -c 5000000 /dev/urandom > /var/www/html/5mb.bin
nft add table inet hostfw 2>/dev/null || true
nft 'add chain inet hostfw input { type filter hook input priority 0; policy accept; }'
nft add rule inet hostfw input icmp type destination-unreachable drop
