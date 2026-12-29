#!/usr/bin/env bash
# Run Suricata 7 offline against lan.pcap with a rule file and summarise the alerts.
# Usage: scripts/run_suricata.sh <rules-file> <pcap> <outdir>
set -euo pipefail
rules=${1:?rules file}; pcap=${2:?pcap}; out=${3:?output dir}
mkdir -p "$out"
rm -f "$out/fast.log" "$out/eve.json" "$out/stats.log"   # Suricata appends; start clean
suricata -v -r "$pcap" -S "$rules" -l "$out" -k none \
  --set vars.address-groups.HOME_NET="[10.2.0.0/16]" \
  --set vars.address-groups.EXTERNAL_NET="!\$HOME_NET" \
  --set vars.address-groups.DNS_SERVERS="[10.2.100.53]" \
  --set vars.address-groups.MODBUS_CLIENT="[10.2.50.5]" >"$out/run.txt" 2>&1 || true
grep -E '^Error: detect-parse:' "$out/run.txt" | cut -c1-120 || true
echo "rules loaded: $(grep -oE '[0-9]+ rules successfully loaded, [0-9]+ rules failed' "$out/run.txt" || echo '?')"
echo "alerts: $(wc -l <"$out/fast.log")"
sed -E 's/^[^[]*\[\*\*\] \[1:([0-9]+):[0-9]+\] ([^[]*) \[\*\*\].*\{[A-Z]+\} ([0-9.:]+) -> ([0-9.:]+)$/\1  \3 -> \4  \2/' "$out/fast.log" | sort | uniq -c
