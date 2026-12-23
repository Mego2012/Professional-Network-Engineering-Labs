#!/usr/bin/env bash
# start-c2-listener.sh - LNX01 side of lab 03-06: lab DNS names for the simulated C2 and an HTTP
# listener that only logs requests. Also starts a packet capture of CL01's traffic.
# Usage: sudo bash start-c2-listener.sh   (Ctrl+C stops the listener; the capture keeps running until killed)
set -euo pipefail
cat > /etc/dnsmasq.d/c2-sim.conf <<CONF
address=/cdn-sync.lab.example.com/10.0.10.31
address=/telemetry-cache.lab.example.com/10.0.10.31
CONF
systemctl restart dnsmasq
ufw allow from 10.0.10.0/24 to any port 8080 proto tcp >/dev/null
mkdir -p /srv/c2-sim /var/tmp/lab0306
tcpdump -i ens3 -nn -w /var/tmp/lab0306/cl01.pcap host 10.0.10.21 >/dev/null 2>&1 &
echo "tcpdump PID $! writing /var/tmp/lab0306/cl01.pcap"
cd /srv/c2-sim
python3 -m http.server 8080 --bind 10.0.10.31 2>&1 | tee -a /var/tmp/lab0306/c2-http.log
