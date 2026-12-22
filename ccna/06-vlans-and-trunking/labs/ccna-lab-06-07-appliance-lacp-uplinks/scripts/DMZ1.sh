#!/usr/bin/env bash
# DMZ1 - web server in the DMZ for ccna-lab-06-07-appliance-lacp-uplinks.
# Run as root on Linux with iproute2 and python3. Static review only - not executed on an emulator.
set -euo pipefail
NIC="${NIC:-eth0}"     # NIC cabled to DSW1 Gi1/0 (access VLAN 200)
ip link set "$NIC" up
ip address replace 10.0.200.10/24 dev "$NIC"
ip route replace default via 10.0.200.1
mkdir -p /srv/www && echo "DMZ1 web server" > /srv/www/index.html
nohup python3 -m http.server 80 --directory /srv/www >/var/log/dmz1-http.log 2>&1 &
echo "HTTP server started on 10.0.200.10:80"
