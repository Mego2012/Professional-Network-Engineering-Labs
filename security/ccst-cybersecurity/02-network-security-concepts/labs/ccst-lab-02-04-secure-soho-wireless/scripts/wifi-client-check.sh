#!/usr/bin/env bash
# Show what a Linux Wi-Fi client actually negotiated: SSID, security (WPA2/WPA3), PMF, band and signal.
#   ./wifi-client-check.sh [wlan-interface]
set -u
ifc="${1:-$(iw dev | awk '/Interface/ {print $2; exit}')}"
echo "== Interface ${ifc}"
iw dev "${ifc}" link
echo "== Networks in range (security column: WPA2 / WPA3 / WEP / --)"
nmcli -f IN-USE,SSID,BSSID,CHAN,SIGNAL,SECURITY dev wifi list ifname "${ifc}"
echo "== Active connection security settings"
con="$(nmcli -t -f NAME,DEVICE con show --active | awk -F: -v d="${ifc}" '$2 == d {print $1}')"
if [[ -n "${con}" ]]; then
  nmcli -f 802-11-wireless.ssid,802-11-wireless.hidden,802-11-wireless-security.key-mgmt,802-11-wireless-security.pmf con show "${con}"
fi
echo "== Supplicant view (key management and cipher)"
if command -v wpa_cli > /dev/null; then wpa_cli -i "${ifc}" status 2>/dev/null | grep -E "^(ssid|key_mgmt|pairwise_cipher|group_cipher|pmf|wpa_state)="; fi
