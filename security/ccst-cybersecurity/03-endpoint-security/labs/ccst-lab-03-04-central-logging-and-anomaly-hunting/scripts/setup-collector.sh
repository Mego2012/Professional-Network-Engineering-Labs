#!/usr/bin/env bash
# setup-collector.sh - LNX01 for lab 03-04: rsyslog collector, lab DNS name for the simulated C2,
# and a tiny HTTP listener on TCP 8080 that only logs requests (it serves an empty directory).
# Usage: sudo bash setup-collector.sh /path/to/configs
set -euo pipefail
CONF_DIR="${1:-../configs}"

install -m 0644 "$CONF_DIR/rsyslog-collector.conf" /etc/rsyslog.d/10-collector.conf
rsyslogd -N1
systemctl restart rsyslog
ufw allow from 10.0.10.0/24 to any port 514 proto tcp
ufw allow from 10.0.10.0/24 to any port 8080 proto tcp

# Simulated command-and-control name used by the beacon simulator
echo "address=/updates.badcdn.lab.example.com/10.0.10.31" > /etc/dnsmasq.d/c2-sim.conf
systemctl restart dnsmasq

mkdir -p /srv/c2-sim
echo "Start the listener in a separate terminal:"
echo "  cd /srv/c2-sim && python3 -m http.server 8080 --bind 10.0.10.31 2>&1 | tee -a /var/log/c2-sim.log"
