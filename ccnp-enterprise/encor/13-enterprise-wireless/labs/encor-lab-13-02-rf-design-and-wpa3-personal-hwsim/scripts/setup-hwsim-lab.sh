#!/usr/bin/env bash
# Build the Linux side of lab encor-lab-13-02 on WLAN-HOST (run as root):
#   - two virtual radios with mac80211_hwsim (no Wi-Fi hardware needed)
#   - 802.1Q subinterfaces of the uplink bridged per SSID (br10, br30) + management VLAN 99
#   - the second radio moved into network namespace "sta" to act as the client
# Usage: sudo UPLINK=eth0 ./setup-hwsim-lab.sh      (default uplink: eth0)
# Undo:  sudo ./setup-hwsim-lab.sh teardown
# Static review only - not executed.
set -euo pipefail

UPLINK="${UPLINK:-eth0}"
MGMT_IP="${MGMT_IP:-10.0.99.20/24}"

hwsim_phys() {
    # phy names whose driver is mac80211_hwsim, in index order
    for p in /sys/class/ieee80211/*; do
        [ -e "$p" ] || continue
        if readlink -f "$p/device/driver" | grep -q hwsim; then basename "$p"; fi
    done | sort -V
}

teardown() {
    pkill -F /run/hostapd-lab.pid 2>/dev/null || true
    ip netns pids sta 2>/dev/null | xargs -r kill 2>/dev/null || true
    ip netns del sta 2>/dev/null || true
    for v in 10 30 99; do ip link del "${UPLINK}.${v}" 2>/dev/null || true; done
    for b in br10 br30; do ip link del "$b" 2>/dev/null || true; done
    modprobe -r mac80211_hwsim 2>/dev/null || true
    echo "teardown complete"
}

if [ "${1:-}" = "teardown" ]; then teardown; exit 0; fi

modprobe mac80211_hwsim radios=2
ip link set hwsim0 up                       # global monitor interface: sees every frame on every radio

ip link set "$UPLINK" up
for v in 10 30; do
    ip link add link "$UPLINK" name "${UPLINK}.${v}" type vlan id "$v"
    ip link add "br${v}" type bridge
    ip link set "${UPLINK}.${v}" master "br${v}"
    ip link set "${UPLINK}.${v}" up
    ip link set "br${v}" up
done
ip link add link "$UPLINK" name "${UPLINK}.99" type vlan id 99
ip addr add "$MGMT_IP" dev "${UPLINK}.99"
ip link set "${UPLINK}.99" up

# phy detection by driver; override with AP_PHY=phyN STA_PHY=phyM if your kernel names them differently
mapfile -t PHYS < <(hwsim_phys)
AP_PHY="${AP_PHY:-${PHYS[0]:-}}"
STA_PHY="${STA_PHY:-${PHYS[1]:-}}"
if [ -z "$AP_PHY" ] || [ -z "$STA_PHY" ]; then
    echo "could not identify two hwsim radios; check 'iw dev' and set AP_PHY/STA_PHY" >&2
    exit 1
fi

# keep NetworkManager away from the lab radios (desktop installs only)
if command -v nmcli >/dev/null; then
    for n in "/sys/class/ieee80211/${AP_PHY}/device/net/"* "/sys/class/ieee80211/${STA_PHY}/device/net/"*; do
        nmcli device set "$(basename "$n")" managed no || true
    done
fi

ip netns add sta
iw phy "$STA_PHY" set netns name sta
ip -n sta link set lo up

echo "AP radio:     ${AP_PHY} -> $(basename "/sys/class/ieee80211/${AP_PHY}/device/net/"*)"
echo "Client radio: ${STA_PHY} (namespace sta) -> $(ip netns exec sta iw dev | awk '/Interface/ {print $2}')"
