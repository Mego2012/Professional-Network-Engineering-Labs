#!/usr/bin/env bash
# Lab 02-09: the sensor's capture job as handed over (contains planted faults - see the lab README, Task 6).
# Usage: sudo bash sensor_capture.sh <interface> <output-dir>
set -euo pipefail
IFACE=${1:-eth1}
OUT=${2:-/var/tmp/sensor}
mkdir -p "$OUT"
# "Keep only the interesting traffic to save disk"
FILTER='tcp or (udp and not port 4789)'
exec tcpdump -i "$IFACE" -nn -s 0 -G 900 -W 8 -w "$OUT/sensor-%H%M.pcap" "$FILTER"
