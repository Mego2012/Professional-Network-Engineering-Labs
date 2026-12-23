#!/usr/bin/env bash
# Run inside a guest (encor-lab-08-05, Task 7): repeatable CPU and network figures for the comparison table.
# Usage: ./measure.sh <iperf3-server-ip>     (start "iperf3 -s" on the other VM first)
set -euo pipefail
SERVER="${1:?usage: $0 <iperf3-server-ip>}"
echo "== hypervisor as seen by the guest"
systemd-detect-virt || true
lscpu | grep -Ei 'model name|hypervisor vendor|^CPU\(s\)'
echo "== CPU: SHA-256 throughput, 3 s"
openssl speed -seconds 3 sha256 2>/dev/null | tail -1
echo "== network: 10 s TCP to $SERVER"
iperf3 -c "$SERVER" -t 10 | tail -3
