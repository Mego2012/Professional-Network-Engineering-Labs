#!/usr/bin/env bash
# setup-srv-svc01.sh - builds SRV-SVC01 (Ubuntu Server 24.04 LTS) for project
# 05-redundant-core-network. One Linux server provides the infrastructure services
# that the redundant network depends on (there is no Windows server in this project):
#   * ISC Kea DHCPv4 - answers requests relayed by HQ-DSW1/HQ-DSW2 (ip helper-address 10.0.100.20)
#   * rsyslog         - central syslog for all network devices, one file per host
#   * chrony          - NTP client of both edge routers (10.0.0.1 preferred, 10.0.0.2)
#   * net-snmp tools  - SNMPv3 polling of the network (user snmpmon, authPriv)
#
# Static review only - not executed on an emulator.
# Usage: sudo ./setup-srv-svc01.sh [--dry-run]
set -euo pipefail

DRY_RUN=0
[[ "${1:-}" == "--dry-run" ]] && DRY_RUN=1
run() { if (( DRY_RUN )); then echo "DRY-RUN: $*"; else eval "$@"; fi; }
[[ $EUID -eq 0 ]] || { echo "Run as root (sudo)." >&2; exit 1; }

IFACE="${IFACE:-ens3}"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

# --- 1. Addressing: VLAN 100, gateway = VRRP 100 virtual address
cat > "$STAGE/60-srv-svc01.yaml" <<EOF
network:
  version: 2
  ethernets:
    ${IFACE}:
      dhcp4: false
      addresses: [10.0.100.20/24]
      routes:
        - to: default
          via: 10.0.100.1
      nameservers:
        addresses: [192.0.2.53]
EOF
run "install -m 600 $STAGE/60-srv-svc01.yaml /etc/netplan/60-srv-svc01.yaml"
run "netplan apply"
run "hostnamectl set-hostname srv-svc01"

run "apt-get update -q"
run "DEBIAN_FRONTEND=noninteractive apt-get install -y -q kea-dhcp4-server rsyslog chrony snmp"

# --- 2. Kea DHCPv4. Relayed packets arrive with giaddr = 10.0.10.2/.3 or 10.0.20.2/.3,
#        which Kea matches to the subnet; option 3 is the HSRP/VRRP virtual address.
cat > "$STAGE/kea-dhcp4.conf" <<'EOF'
{
  "Dhcp4": {
    "interfaces-config": { "interfaces": [ "*" ], "dhcp-socket-type": "udp" },
    "lease-database": { "type": "memfile", "persist": true, "name": "/var/lib/kea/kea-leases4.csv" },
    "valid-lifetime": 28800,
    "option-data": [
      { "name": "domain-name-servers", "data": "192.0.2.53" },
      { "name": "domain-name", "data": "corp.example.com" },
      { "name": "ntp-servers", "data": "10.0.0.1, 10.0.0.2" }
    ],
    "subnet4": [
      {
        "id": 10,
        "subnet": "10.0.10.0/24",
        "pools": [ { "pool": "10.0.10.50 - 10.0.10.254" } ],
        "option-data": [ { "name": "routers", "data": "10.0.10.1" } ]
      },
      {
        "id": 20,
        "subnet": "10.0.20.0/24",
        "pools": [ { "pool": "10.0.20.50 - 10.0.20.254" } ],
        "option-data": [ { "name": "routers", "data": "10.0.20.1" } ]
      }
    ],
    "loggers": [ { "name": "kea-dhcp4", "output_options": [ { "output": "syslog" } ], "severity": "INFO" } ]
  }
}
EOF
run "install -m 644 $STAGE/kea-dhcp4.conf /etc/kea/kea-dhcp4.conf"
run "kea-dhcp4 -t /etc/kea/kea-dhcp4.conf"
run "systemctl enable --now kea-dhcp4-server"

# --- 3. rsyslog: loopbacks (10.0.0.0/24) and access switch SVIs (10.0.99.0/24)
cat > "$STAGE/10-network-devices.conf" <<'EOF'
module(load="imudp")
module(load="imtcp")
$AllowedSender UDP, 10.0.0.0/24, 10.0.99.0/24
$AllowedSender TCP, 10.0.0.0/24, 10.0.99.0/24
template(name="PerHost" type="string" string="/var/log/network/%HOSTNAME%.log")
ruleset(name="remote") {
  action(type="omfile" dynaFile="PerHost" createDirs="on")
  stop
}
input(type="imudp" port="514" ruleset="remote")
input(type="imtcp" port="514" ruleset="remote")
EOF
run "install -m 644 $STAGE/10-network-devices.conf /etc/rsyslog.d/10-network-devices.conf"
run "systemctl restart rsyslog"

# --- 4. chrony: both edge routers, the primary preferred
run "sed -i -E 's/^(pool|server) /#&/' /etc/chrony/chrony.conf"
run "printf 'server 10.0.0.1 iburst prefer\nserver 10.0.0.2 iburst\n' >> /etc/chrony/chrony.conf"
run "systemctl restart chrony"

# --- 5. SNMPv3 polling credentials, entered interactively and kept root-only
if (( ! DRY_RUN )); then
  read -r -s -p "SNMPv3 auth (SHA) passphrase for snmpmon: " AUTHPASS; echo
  read -r -s -p "SNMPv3 priv (AES) passphrase for snmpmon: " PRIVPASS; echo
  umask 077
  mkdir -p /root/.snmp
  printf 'defSecurityName snmpmon\ndefSecurityLevel authPriv\ndefAuthType SHA\ndefPrivType AES\ndefAuthPassphrase %s\ndefPrivPassphrase %s\n' \
    "$AUTHPASS" "$PRIVPASS" > /root/.snmp/snmp.conf
  unset AUTHPASS PRIVPASS
fi

echo "Done. Check: journalctl -u kea-dhcp4-server; ls /var/log/network; chronyc sources; snmpwalk 10.0.0.3 sysName"
