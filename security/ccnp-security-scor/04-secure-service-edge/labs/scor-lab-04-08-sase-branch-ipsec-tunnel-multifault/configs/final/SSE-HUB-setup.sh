#!/usr/bin/env bash
# SSE-HUB - interfaces, XFRM tunnel interfaces, routing, DNS resolver address. Run once as root.
set -euo pipefail
ip addr add 198.51.100.100/24 dev eth0 2>/dev/null || true
ip addr add 198.51.100.101/24 dev eth0 2>/dev/null || true
ip route replace default via 198.51.100.1
ip addr add 10.0.100.1/24 dev eth1 2>/dev/null || true          # "DC" behind the private-access path
ip link add dummy53 type dummy 2>/dev/null || true
ip addr add 10.255.53.53/32 dev dummy53 2>/dev/null || true      # SSE resolver reached through the tunnel
ip link set dummy53 up
for n in 1 2; do
  ip link add "xfrm$n" type xfrm dev eth0 if_id "$n" 2>/dev/null || true
  ip addr add "169.254.${n}0.1/30" dev "xfrm$n" 2>/dev/null || true
  ip link set "xfrm$n" mtu 1400 up
done
# branch prefix: primary via hub1, backup via hub2 (higher metric)
ip route replace 10.1.10.0/24 dev xfrm1 metric 10
ip route add 10.1.10.0/24 dev xfrm2 metric 20 2>/dev/null || true
sysctl -w net.ipv4.ip_forward=1
nft -f /etc/nftables.d/sse-cdfw.nft
systemctl restart strongswan unbound
swanctl --load-all
