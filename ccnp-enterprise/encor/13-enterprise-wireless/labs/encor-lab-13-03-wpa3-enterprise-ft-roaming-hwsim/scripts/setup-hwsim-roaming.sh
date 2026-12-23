#!/usr/bin/env bash
# Build the Linux side of lab encor-lab-13-03 on WLAN-HOST (run as root):
#   - three virtual radios (mac80211_hwsim): radio 0 = AP1, radio 1 = AP2, radio 2 = client
#   - br10 = uplink VLAN 10 + both AP interfaces (one subnet: Layer 2 roaming)
#   - management VLAN 99 address, client radio in network namespace "sta"
# Usage: sudo UPLINK=eth0 ./setup-hwsim-roaming.sh       Undo: sudo ./setup-hwsim-roaming.sh teardown
# Static review only - not executed.
set -euo pipefail

UPLINK="${UPLINK:-eth0}"
MGMT_IP="${MGMT_IP:-10.0.99.20/24}"

hwsim_phys() {
    for p in /sys/class/ieee80211/*; do
        [ -e "$p" ] || continue
        if readlink -f "$p/device/driver" | grep -q hwsim; then basename "$p"; fi
    done | sort -V
}

teardown() {
    pkill -F /run/hostapd-lab13-03.pid 2>/dev/null || true
    ip netns pids sta 2>/dev/null | xargs -r kill 2>/dev/null || true
    ip netns del sta 2>/dev/null || true
    tc qdisc del dev lo root 2>/dev/null || true
    ip link del "${UPLINK}.10" 2>/dev/null || true
    ip link del "${UPLINK}.99" 2>/dev/null || true
    ip link del br10 2>/dev/null || true
    modprobe -r mac80211_hwsim 2>/dev/null || true
    echo "teardown complete"
}

if [ "${1:-}" = "teardown" ]; then teardown; exit 0; fi

modprobe mac80211_hwsim radios=3
ip link set hwsim0 up

ip link set "$UPLINK" up
ip link add link "$UPLINK" name "${UPLINK}.10" type vlan id 10
ip link add br10 type bridge
ip link set "${UPLINK}.10" master br10
ip link set "${UPLINK}.10" up
ip link set br10 up
ip link add link "$UPLINK" name "${UPLINK}.99" type vlan id 99
ip addr add "$MGMT_IP" dev "${UPLINK}.99"
ip link set "${UPLINK}.99" up

mapfile -t PHYS < <(hwsim_phys)
STA_PHY="${STA_PHY:-${PHYS[2]:-}}"
if [ -z "$STA_PHY" ]; then
    echo "could not identify the third hwsim radio; check 'iw dev' and set STA_PHY" >&2
    exit 1
fi
if command -v nmcli >/dev/null; then
    for p in "${PHYS[@]}"; do
        for n in "/sys/class/ieee80211/${p}/device/net/"*; do
            nmcli device set "$(basename "$n")" managed no || true
        done
    done
fi

ip netns add sta
iw phy "$STA_PHY" set netns name sta
ip -n sta link set lo up

iw dev
echo "client radio ${STA_PHY} is in namespace sta:"
ip netns exec sta iw dev
