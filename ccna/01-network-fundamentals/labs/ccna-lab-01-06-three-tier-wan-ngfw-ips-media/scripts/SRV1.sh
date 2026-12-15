#!/usr/bin/env bash
# SRV1 - intranet application server for ccna-lab-01-06-three-tier-wan-ngfw-ips-media
# Run as root on a Linux node with iproute2 and python3. Static review only.
set -euo pipefail

IFACE="${IFACE:-eth0}"

ip link set "$IFACE" up
ip address replace 10.0.100.10/24 dev "$IFACE"
ip route replace default via 10.0.100.1

mkdir -p /srv/www/admin
printf 'SRV1 intranet application - HQ data center\n' > /srv/www/index.html
printf 'SRV1 admin console - must never be reachable from the branch\n' > /srv/www/admin/index.html

nohup python3 -m http.server 8080 --bind 10.0.100.10 --directory /srv/www \
    > /var/log/srv1-http.log 2>&1 &
sleep 1
ss -tlnp | grep ':8080' || echo "web service did not start - check /var/log/srv1-http.log"
