#!/usr/bin/env bash
# CLOUD-VM - IaaS instance in the VPC subnet 172.16.10.0/24. Run as root on Linux with python3 and curl.
# Static review only.
set -euo pipefail
IFACE="${IFACE:-eth0}"
ip link set "$IFACE" up
ip address replace 172.16.10.10/24 dev "$IFACE"
ip route replace default via 172.16.10.1
mkdir -p /srv/www
printf 'CLOUD-VM in VPC 172.16.10.0/24\n' > /srv/www/index.html
nohup python3 -m http.server 80 --bind 172.16.10.10 --directory /srv/www > /var/log/cloudvm-http.log 2>&1 &
sleep 1
ss -tlnp | grep ':80 ' || echo "web service did not start - check /var/log/cloudvm-http.log"
