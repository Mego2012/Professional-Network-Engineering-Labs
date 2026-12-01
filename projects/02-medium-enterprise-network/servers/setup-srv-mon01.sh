#!/usr/bin/env bash
# setup-srv-mon01.sh - builds SRV-MON01 (Ubuntu Server 22.04/24.04 LTS) for
# project 02-medium-enterprise-network:
#   * rsyslog  - receives syslog (UDP/TCP 514) from every network device, one file per host
#   * chrony   - NTP client of HQ-R1 (10.0.0.1)
#   * net-snmp - snmpwalk/snmpget tools and snmptrapd for SNMPv3 traps from user "snmpmon"
#
# Static review only - not executed on an emulator.
# Usage: sudo ./setup-srv-mon01.sh            (prompts for the SNMPv3 passphrases)
#        sudo ./setup-srv-mon01.sh --dry-run  (prints the actions only)
# Secrets are read with "read -s" and never written to this script or the shell history.
set -euo pipefail

DRY_RUN=0
[[ "${1:-}" == "--dry-run" ]] && DRY_RUN=1

run() {
  if (( DRY_RUN )); then echo "DRY-RUN: $*"; else eval "$@"; fi
}

[[ $EUID -eq 0 ]] || { echo "Run as root (sudo)." >&2; exit 1; }

# --- 1. Static addressing (netplan). Interface name may differ (ens3, eth0 ...).
IFACE="${IFACE:-ens3}"
cat > /tmp/60-srv-mon01.yaml <<EOF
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
        addresses: [10.0.100.10]
        search: [corp.example.com]
EOF
run "install -m 600 /tmp/60-srv-mon01.yaml /etc/netplan/60-srv-mon01.yaml"
run "netplan apply"
run "hostnamectl set-hostname srv-mon01"

# --- 2. Packages
run "apt-get update -q"
run "DEBIAN_FRONTEND=noninteractive apt-get install -y -q rsyslog chrony snmp snmptrapd"

# --- 3. rsyslog: accept remote logs only from the infrastructure ranges, file per host
cat > /tmp/10-network-devices.conf <<'EOF'
module(load="imudp")
module(load="imtcp")
$AllowedSender UDP, 10.0.0.0/24, 10.0.99.0/24, 10.255.0.0/24
$AllowedSender TCP, 10.0.0.0/24, 10.0.99.0/24, 10.255.0.0/24
template(name="PerHost" type="string" string="/var/log/network/%HOSTNAME%.log")
ruleset(name="remote") {
  action(type="omfile" dynaFile="PerHost" createDirs="on")
  stop
}
input(type="imudp" port="514" ruleset="remote")
input(type="imtcp" port="514" ruleset="remote")
EOF
run "install -m 644 /tmp/10-network-devices.conf /etc/rsyslog.d/10-network-devices.conf"
cat > /tmp/network-logrotate <<'EOF'
/var/log/network/*.log {
  daily
  rotate 30
  compress
  missingok
  notifempty
  postrotate
    /usr/lib/rsyslog/rsyslog-rotate
  endscript
}
EOF
run "install -m 644 /tmp/network-logrotate /etc/logrotate.d/network-devices"
run "systemctl restart rsyslog"

# --- 4. chrony: follow the enterprise NTP source
run "sed -i -E 's/^(pool|server) /#&/' /etc/chrony/chrony.conf"
run "echo 'server 10.0.0.1 iburst' >> /etc/chrony/chrony.conf"
run "systemctl restart chrony"

# --- 5. SNMPv3 trap receiver - same user/auth/priv as the Cisco "snmpmon" user.
# Engine IDs differ per device; for informs/traps net-snmp needs the sender engine ID,
# so traps are accepted per device with -e <engineID> (see README section 7).
read -r -s -p "SNMPv3 auth (SHA) passphrase for snmpmon: " AUTHPASS; echo
read -r -s -p "SNMPv3 priv (AES) passphrase for snmpmon: " PRIVPASS; echo
if (( DRY_RUN )); then
  echo "DRY-RUN: write /etc/snmp/snmptrapd.conf with authUser log snmpmon priv"
else
  umask 077
  {
    echo "authUser log,execute snmpmon priv"
    echo "# createUser lines per device engine ID are appended by the operator:"
    echo "# createUser -e 0x<engineID> snmpmon SHA <auth> AES <priv>"
  } > /etc/snmp/snmptrapd.conf
  # Default snmp tool credentials for interactive polling (root-only file).
  mkdir -p /root/.snmp
  {
    echo "defSecurityName snmpmon"
    echo "defSecurityLevel authPriv"
    echo "defAuthType SHA"
    echo "defPrivType AES"
    echo "defAuthPassphrase ${AUTHPASS}"
    echo "defPrivPassphrase ${PRIVPASS}"
  } > /root/.snmp/snmp.conf
  systemctl enable --now snmptrapd
fi
unset AUTHPASS PRIVPASS

echo "Done. Test: logger -n 127.0.0.1 test; snmpwalk 10.0.0.1 sysName; chronyc sources"
