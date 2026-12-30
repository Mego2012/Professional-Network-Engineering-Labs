#!/usr/bin/env bash
# Offline telemetry pipeline: pcap -> softflowd (exporter) -> nfcapd (collector) -> nfdump -> flow_detect.py
# Needs softflowd, nfdump (nfcapd), python3-scapy. Usage: run-pipeline.sh [workdir] [9|10]
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="${1:-/tmp/flowlab}"
VER="${2:-10}"
PORT=9995
mkdir -p "$WORK/nf"
[ -f "$WORK/traffic.pcap" ] || python3 "$HERE/make_flows_pcap.py" "$WORK/traffic.pcap"
nfcapd -l "$WORK/nf" -p "$PORT" -b 127.0.0.1 > "$WORK/nfcapd.log" 2>&1 &
NPID=$!
trap 'kill "$NPID" 2>/dev/null || true' EXIT
sleep 1
softflowd -r "$WORK/traffic.pcap" -n "127.0.0.1:$PORT" -v "$VER" -t maxlife=300 | tail -3
sleep 2
kill "$NPID"; wait "$NPID" 2>/dev/null || true
trap - EXIT
grep -o "Flows: [0-9]*, Packets: [0-9]*, Bytes: [0-9]*" "$WORK/nfcapd.log" | tail -1
nfdump -R "$WORK/nf" -s srcip/bytes -n 3 | sed -n '1,5p'
nfdump -R "$WORK/nf" -q -o "fmt:%ts,%sa,%da,%sp,%dp,%pr,%flg,%pkt,%byt" > "$WORK/flows.txt"
python3 "$HERE/flow_detect.py" "$WORK/flows.txt"
