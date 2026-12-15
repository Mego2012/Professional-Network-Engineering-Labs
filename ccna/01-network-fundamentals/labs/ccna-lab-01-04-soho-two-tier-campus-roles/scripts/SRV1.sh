#!/usr/bin/env bash
# SRV1 - intranet web server for ccna-lab-01-04-soho-two-tier-campus-roles
# Run as root on an Ubuntu/Debian (or any Linux with iproute2 and python3) node.
# Static review only - not executed on an emulator.
set -euo pipefail

IFACE="${IFACE:-eth0}"          # change to ens3 / ens4 if your image names the NIC differently

ip link set "$IFACE" up
ip address replace 10.0.100.10/24 dev "$IFACE"
ip route replace default via 10.0.100.1

mkdir -p /srv/www
printf 'SRV1 intranet - campus server VLAN 100\n' > /srv/www/index.html

# A server is defined by the service it offers: here HTTP on TCP 8080, bound to the LAN address.
nohup python3 -m http.server 8080 --bind 10.0.100.10 --directory /srv/www \
    > /var/log/srv1-http.log 2>&1 &
sleep 1
ss -tlnp | grep ':8080' || echo "web service did not start - check /var/log/srv1-http.log"
