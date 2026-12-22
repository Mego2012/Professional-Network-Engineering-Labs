#!/usr/bin/env bash
# FW1 - Linux stand-in for a firewall appliance, for ccna-lab-06-07-appliance-lacp-uplinks.
#   eth1 + eth2 -> bond0 (IEEE 802.3ad / LACP) -> VLAN 100 (inside) and VLAN 200 (DMZ, FW1 is the gateway)
#   eth0        -> out-of-band management in its own VRF "mgmt" (VLAN 99 access port)
# Run as root on Ubuntu 22.04/24.04 (iproute2, nftables, kernel bonding and VRF modules).
# Static review only - not executed on an emulator.
set -euo pipefail

MGMT="${MGMT:-eth0}"; M1="${M1:-eth1}"; M2="${M2:-eth2}"

modprobe bonding 2>/dev/null || true
modprobe vrf 2>/dev/null || true

# 1. LACP bundle. Members must be down before they join the bond.
ip link add bond0 type bond mode 802.3ad miimon 100 xmit_hash_policy layer3+4 2>/dev/null || true
for m in "$M1" "$M2"; do
    ip link set "$m" down
    ip link set "$m" master bond0
done
ip link set bond0 up

# 2. VLAN interfaces on the bundle (the switch side is an 802.1Q trunk, native 999 unused)
for v in 100 200; do
    ip link add link bond0 name "bond0.$v" type vlan id "$v" 2>/dev/null || true
    ip link set "bond0.$v" up
done
ip address replace 10.0.100.2/24 dev bond0.100
ip address replace 10.0.200.1/24 dev bond0.200
ip route replace 10.0.10.0/24 via 10.0.100.1
sysctl -w net.ipv4.ip_forward=1 >/dev/null

# 3. Out-of-band management in a separate routing table, as appliances do with a "management-only" port
ip link add mgmt type vrf table 10 2>/dev/null || true
ip link set mgmt up
ip link set "$MGMT" master mgmt
ip link set "$MGMT" up
ip address replace 10.0.99.20/24 dev "$MGMT"
ip route replace table 10 default via 10.0.99.1
sysctl -w net.ipv4.tcp_l3mdev_accept=1 >/dev/null   # let sshd in the default VRF accept sessions arriving on eth0

# 4. Policy: USERS may reach the DMZ web server (HTTP and ping); the DMZ may not open connections inward
nft -f - <<'NFT'
table inet fw
delete table inet fw
table inet fw {
    chain forward {
        type filter hook forward priority 0; policy drop;
        ct state established,related accept
        iifname "bond0.100" oifname "bond0.200" ip daddr 10.0.200.10 tcp dport 80 accept
        iifname "bond0.100" oifname "bond0.200" icmp type echo-request accept
        counter log prefix "FW1-DROP " drop
    }
}
NFT

cat /proc/net/bonding/bond0 | grep -E 'Bonding Mode|Aggregator ID|Slave Interface|Partner Mac'
ip -br address show
