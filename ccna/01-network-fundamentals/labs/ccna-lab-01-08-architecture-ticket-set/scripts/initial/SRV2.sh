#!/usr/bin/env bash
# SRV2 - published web server (initial state) for ccna-lab-01-08-architecture-ticket-set.
# Ticket-set starting state: may contain deliberate faults. Do not read before solving.
# Run as root on Linux with python3. Static review only.
set -euo pipefail
IFACE="${IFACE:-eth0}"
ip link set "$IFACE" up
ip address replace 10.30.130.10/24 dev "$IFACE"
ip route replace default via 10.30.130.1
mkdir -p /srv/www
printf 'SRV2 public web site\n' > /srv/www/index.html
nohup python3 -m http.server 80 --bind 127.0.0.1 --directory /srv/www > /var/log/srv2-http.log 2>&1 &
sleep 1
ss -tlnp | grep ':80 ' || echo "web service did not start - check /var/log/srv2-http.log"
