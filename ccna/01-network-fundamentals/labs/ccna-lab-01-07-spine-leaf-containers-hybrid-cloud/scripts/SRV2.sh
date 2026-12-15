#!/usr/bin/env bash
# SRV2 - bare-metal database/web server on LEAF2 (VLAN 130). Run as root on Linux with python3 and curl.
# Static review only.
set -euo pipefail
IFACE="${IFACE:-eth0}"
ip link set "$IFACE" up
ip address replace 10.20.130.10/24 dev "$IFACE"
ip route replace default via 10.20.130.1
mkdir -p /srv/www
printf 'SRV2 on LEAF2 - on-premises\n' > /srv/www/index.html
nohup python3 -m http.server 80 --bind 10.20.130.10 --directory /srv/www > /var/log/srv2-http.log 2>&1 &
sleep 1
ss -tlnp | grep ':80 ' || echo "web service did not start - check /var/log/srv2-http.log"
