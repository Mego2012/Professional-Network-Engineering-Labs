#!/usr/bin/env bash
# Guided packet-capture tour of seven TCP/IP protocols on the isolated lab LAN.
# Run on KALI1 (or any capture host):  sudo ./protocol-tour.sh eth0 <step>
# Each step captures for a limited time while you generate the traffic named in the README, then prints only the
# fields that show the protocol's weakness. Captures are written to ./captures/.
set -euo pipefail
ifc="${1:?interface}"
step="${2:?tcp|udp|http|arp|icmp|dhcp|dns|synflood}"
secs="${SECS:-45}"
mkdir -p captures
pcap="captures/${step}.pcap"

case "${step}" in
  tcp)      filter="tcp port 80";            show=(-Y "tcp.flags.syn==1 or tcp.flags.fin==1 or tcp.flags.reset==1" -T fields -e ip.src -e ip.dst -e tcp.flags.str -e tcp.seq_raw) ;;
  udp)      filter="udp and not port 53 and not port 67 and not port 68"; show=(-T fields -e ip.src -e ip.dst -e udp.srcport -e udp.dstport -e udp.length) ;;
  http)     filter="tcp port 80";            show=(-Y "http.request" -T fields -e ip.src -e http.request.method -e http.request.uri -e http.authorization) ;;
  arp)      filter="arp";                    show=(-T fields -e arp.opcode -e arp.src.proto_ipv4 -e arp.src.hw_mac -e arp.dst.proto_ipv4) ;;
  icmp)     filter="icmp";                   show=(-T fields -e ip.src -e ip.dst -e icmp.type -e icmp.code -e data.len) ;;
  dhcp)     filter="udp port 67 or udp port 68"; show=(-Y "dhcp" -T fields -e eth.src -e dhcp.option.dhcp -e dhcp.ip.your -e dhcp.option.router -e dhcp.option.domain_name_server) ;;
  dns)      filter="udp port 53";            show=(-Y "dns" -T fields -e ip.src -e dns.id -e dns.qry.name -e dns.a) ;;
  synflood) filter="tcp port 80";            show=(-q -z "io,stat,5,tcp.flags.syn==1 && tcp.flags.ack==0,tcp.flags.syn==1 && tcp.flags.ack==1") ;;
  *) echo "unknown step ${step}"; exit 2 ;;
esac

echo "Capturing '${filter}' on ${ifc} for ${secs}s -> ${pcap}. Generate the traffic now."
timeout "${secs}" tshark -i "${ifc}" -f "${filter}" -w "${pcap}" -q 2>/dev/null || true
echo "== ${step}: fields that matter"
tshark -r "${pcap}" "${show[@]}" 2>/dev/null | head -40
