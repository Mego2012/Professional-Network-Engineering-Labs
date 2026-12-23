#!/usr/bin/env bash
# inventory-linux.sh - read-only hardware and software inventory of a Linux endpoint.
# Usage: sudo bash inventory-linux.sh [output-dir]
# Writes <host>-hardware.txt, <host>-packages.csv and <host>-summary.txt.
set -euo pipefail

OUT="${1:-./inventory}"
HOST="$(hostname -s)"
mkdir -p "$OUT"

{
  echo "host,$HOST"
  echo "collected_utc,$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "os,$(. /etc/os-release && echo "$PRETTY_NAME")"
  echo "kernel,$(uname -r)"
  echo "vendor,$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo unknown)"
  echo "model,$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo unknown)"
  echo "serial,$(cat /sys/class/dmi/id/product_serial 2>/dev/null || echo needs-root)"
  echo "bios_version,$(cat /sys/class/dmi/id/bios_version 2>/dev/null || echo unknown)"
  echo "cpu,$(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2 | sed 's/^ //')"
  echo "memory_kb,$(awk '/MemTotal/ {print $2}' /proc/meminfo)"
  echo "disk_encryption,$(lsblk -o TYPE | grep -qx crypt && echo luks-present || echo none-detected)"
} > "$OUT/$HOST-summary.txt"

if command -v lshw >/dev/null 2>&1; then
  lshw -short > "$OUT/$HOST-hardware.txt" 2>/dev/null || true
fi

echo "package,version" > "$OUT/$HOST-packages.csv"
dpkg-query -W -f='${Package},${Version}\n' >> "$OUT/$HOST-packages.csv"

echo "Wrote $(wc -l < "$OUT/$HOST-packages.csv") lines of package inventory to $OUT"
