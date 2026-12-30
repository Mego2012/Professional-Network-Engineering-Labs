#!/usr/bin/env bash
# Runnable IKEv2 lab in network namespaces: site-to-site HQ-GW <-> BR-GW and remote access RA-CLIENT -> HQ-GW.
# Builds a lab CA with "pki", starts one charon per gateway/client namespace with its own config and vici socket.
# Needs root, iproute2, strongswan-swanctl, charon-systemd, strongswan-pki, libcharon-extra-plugins.
# Usage: vpn-netns.sh up | test | break 1|2|3|fix | down        (work files in $WORK, default /tmp/vpnlab)
# Kernel ESP (xfrm) is used by default. If the kernel lacks ESP support ("unable to add SAD entry" in charon.log),
# run with LIBIPSEC=1 to use strongSwan's userspace IPsec (kernel-libipsec plugin, TUN device) instead.
set -euo pipefail
HERE="$(cd "$(dirname "$0")/.." && pwd)"
WORK="${WORK:-/tmp/vpnlab}"
NS=(vpn-inet vpn-hqgw vpn-hqlan vpn-brgw vpn-brlan vpn-ra)
GWS=(hqgw brgw ra)

down() {
  for g in "${GWS[@]}"; do
    [ -f "$WORK/$g/charon.pid" ] && kill "$(cat "$WORK/$g/charon.pid")" 2>/dev/null || true
  done
  for n in "${NS[@]}"; do ip netns del "$n" 2>/dev/null || true; done
  rm -rf "$WORK"
}

pki_setup() {
  local d="$WORK/pki"; mkdir -p "$d"
  exec 3>&2 2>/dev/null   # pki prints plugin-loading noise on stderr
  pki --gen --type ecdsa --size 384 --outform pem > "$d/ca.key"
  pki --self --ca --lifetime 365 --in "$d/ca.key" --type ecdsa --dn "CN=Lab VPN CA, O=corp.example.com" \
      --outform pem > "$d/lab-ca.pem"
  for host in hq-gw br-gw ra-client; do
    local cn="$host.corp.example.com"
    [ "$host" = ra-client ] && cn="alice.corp.example.com"
    pki --gen --type ecdsa --size 384 --outform pem > "$d/$host.key"
    pki --pub --in "$d/$host.key" | pki --issue --lifetime 30 --cacert "$d/lab-ca.pem" --cakey "$d/ca.key" \
        --dn "CN=$cn" --san "$cn" --flag serverAuth --flag clientAuth --outform pem > "$d/$host.pem"
  done
  exec 2>&3 3>&-
}

instance() { # name ns conf-subdir cert
  local dir="$WORK/$1"
  local LIBIPSEC_LOAD=no
  [ "${LIBIPSEC:-0}" = 1 ] && LIBIPSEC_LOAD=yes
  mkdir -p "$dir"/swanctl/{x509,x509ca,x509ocsp,x509aa,x509ac,x509crl,pubkey,rsa,ecdsa,bliss,pkcs8,pkcs12,private}
  cp "$HERE/configs/strongswan/$3/swanctl.conf" "$dir/swanctl/"
  cp "$WORK/pki/$4.pem" "$dir/swanctl/x509/"; cp "$WORK/pki/$4.key" "$dir/swanctl/private/"
  cp "$WORK/pki/lab-ca.pem" "$dir/swanctl/x509ca/"
  cat > "$dir/strongswan.conf" <<CONF
charon-systemd {
  install_routes = yes
  plugins {
    vici { socket = unix://$dir/charon.vici }
    kernel-libipsec { load = $LIBIPSEC_LOAD }
    bypass-lan { load = no }
  }
  journal { default = -1 }
  syslog { daemon { default = -1 } }
  filelog { lab { path = $dir/charon.log
    flush_line = yes
    default = 1
    ike = 1 } }
}
CONF
  STRONGSWAN_CONF="$dir/strongswan.conf" ip netns exec "$2" /usr/sbin/charon-systemd >/dev/null 2>&1 &
  echo $! > "$dir/charon.pid"
  for _ in $(seq 1 50); do [ -S "$dir/charon.vici" ] && break; sleep 0.1; done
  SWANCTL_DIR="$dir/swanctl" ip netns exec "$2" swanctl --load-all --uri "unix://$dir/charon.vici" 2>/dev/null | tail -1
}

up() {
  down; mkdir -p "$WORK"
  for n in "${NS[@]}"; do ip netns add "$n"; ip -n "$n" link set lo up; done
  ip -n vpn-inet link add br0 type bridge; ip -n vpn-inet link set br0 up
  attach() { # ns ifname ip
    ip link add "$2" netns "$1" type veth peer name "p-$1" netns vpn-inet
    ip -n vpn-inet link set "p-$1" master br0 up
    ip -n "$1" addr add "$3" dev "$2"; ip -n "$1" link set "$2" up
  }
  attach vpn-hqgw outside 203.0.113.1/24
  attach vpn-brgw outside 203.0.113.2/24
  attach vpn-ra   eth0    203.0.113.50/24
  lan() { # gw-ns lan-ns gw-ip host-ip gw
    ip link add inside netns "$1" type veth peer name eth0 netns "$2"
    ip -n "$1" addr add "$3" dev inside; ip -n "$1" link set inside up
    ip -n "$2" addr add "$4" dev eth0; ip -n "$2" link set eth0 up; ip -n "$2" route add default via "$5"
    ip netns exec "$1" sysctl -qw net.ipv4.ip_forward=1
  }
  lan vpn-hqgw vpn-hqlan 10.0.10.1/24 10.0.10.10/24 10.0.10.1
  lan vpn-brgw vpn-brlan 10.20.0.1/24 10.20.0.10/24 10.20.0.1
  # the HQ LAN must route the RA pool back through HQ-GW (default route already does)
  pki_setup
  instance hqgw vpn-hqgw hq hq-gw
  instance brgw vpn-brgw br br-gw
  instance ra   vpn-ra   ra ra-client
  echo "vpn lab up (work dir $WORK)"
}

sw() { SWANCTL_DIR="$WORK/$1/swanctl" ip netns exec "$2" swanctl "${@:3}" --uri "unix://$WORK/$1/charon.vici" 2>/dev/null; }

test_lab() {
  echo "--- site-to-site: traffic from BR LAN triggers the tunnel (start_action = trap)"
  ip netns exec vpn-brlan ping -c 1 -W 2 10.0.10.10 >/dev/null || true   # first packet triggers IKE
  ip netns exec vpn-brlan ping -c 3 -W 2 10.0.10.10 | grep -E "packets transmitted"
  sw brgw vpn-brgw --list-sas | grep -E "s2s-hq|lan-lan|ESTABLISHED|INSTALLED|in |out |local|remote" | sed 's/^ *//' | head -8
  echo "--- remote access: client initiates, receives a virtual IP from ra-pool"
  sw ra vpn-ra --initiate --child corp | grep -E "established|installed|assigned|failed" || true
  ip -n vpn-ra -4 addr show | grep -o "inet 10\.0\.50\.[0-9]*/32" || true
  ip netns exec vpn-ra ping -c 3 -W 2 10.0.10.10 | grep -E "packets transmitted"
  echo "--- HQ-GW SAs"
  sw hqgw vpn-hqgw --list-sas | grep -E "^[a-z0-9-]+: #|^  [a-z-]+: #" || true
  if [ "${LIBIPSEC:-0}" = 1 ]; then
    echo "--- HQ-GW routes via the libipsec TUN device (table 220)"
    ip -n vpn-hqgw route show table 220
  else
    echo "--- HQ-GW xfrm policies (kernel)"
    ip -n vpn-hqgw xfrm policy | grep -E "^src" | sort | uniq
  fi
}

# Inject one fault on BR-GW, reset the tunnel and show what each side logs. "fix" restores the lab configuration.
break_lab() {
  local f="$WORK/brgw/swanctl/swanctl.conf"
  cp "$HERE/configs/strongswan/br/swanctl.conf" "$f"
  case "$1" in
    1) sed -i 's/esp_proposals = aes256gcm16-ecp384/esp_proposals = aes128gcm16-modp2048/' "$f" ;;
    2) sed -i 's/id = "CN=hq-gw.corp.example.com"/id = "CN=hq-fw.corp.example.com"/' "$f" ;;
    3) sed -i 's/remote_ts = 10.0.10.0\/24/remote_ts = 10.0.11.0\/24/' "$f" ;;
    fix) ;;
    *) echo "faults: 1 (ESP proposal) 2 (peer identity) 3 (traffic selectors) | fix"; exit 2 ;;
  esac
  sw brgw vpn-brgw --terminate --ike s2s-hq >/dev/null || true
  sw brgw vpn-brgw --load-all | tail -1
  : > "$WORK/brgw/charon.log"; : > "$WORK/hqgw/charon.log"
  sw brgw vpn-brgw --initiate --child lan-lan --timeout 5 | grep -E "established|failed" || true
  echo "--- BR-GW log"
  grep -E "NO_PROPOSAL|TS_UNACCEPTABLE|AUTHENTICATION_FAILED|constraint|no matching|failed|unacceptable|selected" \
    "$WORK/brgw/charon.log" | cut -c1-150 | head -4
  echo "--- HQ-GW log"
  grep -E "NO_PROPOSAL|TS_UNACCEPTABLE|AUTHENTICATION_FAILED|constraint|no matching|failed|unacceptable|no acceptable|looking for" \
    "$WORK/hqgw/charon.log" | cut -c1-150 | head -4
}

case "${1:-up}" in
  up) up ;;
  test) test_lab ;;
  break) break_lab "${2:-}" ;;
  down) down; echo "vpn lab removed" ;;
  *) echo "usage: $0 up|test|break N|break fix|down"; exit 2 ;;
esac
