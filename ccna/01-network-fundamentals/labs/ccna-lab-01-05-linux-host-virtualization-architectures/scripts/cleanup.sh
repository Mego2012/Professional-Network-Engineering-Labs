#!/usr/bin/env bash
# Remove everything parts A-D created. Run as root on HOST1. Safe to run more than once.
set -uo pipefail

for n in wl-a1 wl-a2 wl-b1 \
         core1 dist1 dist2 acc1 acc2 tt-h1 tt-h2 \
         spine1 spine2 leaf1 leaf2 leaf3 sl-h1 sl-h2 sl-h3 \
         hq br1 br2 inet cloud hq-srv; do
    ip netns del "$n" 2>/dev/null || true      # deleting a namespace also deletes its veth ends
done
for b in br-a br-b; do
    ip link del "$b" 2>/dev/null || true       # the uplinks eth1/eth2 are released automatically
done
ip netns list
echo "Cleanup done"
