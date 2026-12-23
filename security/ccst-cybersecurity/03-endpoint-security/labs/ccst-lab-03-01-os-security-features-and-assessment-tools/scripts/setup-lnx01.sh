#!/usr/bin/env bash
# setup-lnx01.sh - prepare LNX01 for lab 03-01 (Ubuntu Server 24.04 LTS).
# Installs tcpdump and dnsmasq, publishes lab DNS records for lab.example.com,
# and creates the users and group used by the permissions tasks.
# Run once as root on LNX01 while it temporarily has NAT/Internet access:
#   sudo bash setup-lnx01.sh
# Lab use only. Accounts are created without passwords; set them interactively with passwd.
set -euo pipefail

LAB_IP="10.0.10.31"

if [[ $EUID -ne 0 ]]; then
  echo "Run as root (sudo bash $0)" >&2
  exit 1
fi

apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y tcpdump dnsmasq lshw

# dnsmasq answers only on the lab address so it does not clash with the
# systemd-resolved stub listener on 127.0.0.53.
cat > /etc/dnsmasq.d/lab.conf <<CONF
bind-interfaces
listen-address=${LAB_IP}
no-resolv
domain=lab.example.com
local=/lab.example.com/
address=/lnx01.lab.example.com/${LAB_IP}
address=/cl01.lab.example.com/10.0.10.21
address=/intranet.lab.example.com/${LAB_IP}
mx-host=lab.example.com,mail.lab.example.com,10
address=/mail.lab.example.com/${LAB_IP}
txt-record=lab.example.com,"v=spf1 ip4:10.0.10.0/24 -all"
ptr-record=31.10.0.10.in-addr.arpa,lnx01.lab.example.com
ptr-record=21.10.0.10.in-addr.arpa,cl01.lab.example.com
CONF
systemctl enable --now dnsmasq
systemctl restart dnsmasq

# Users and group for the permissions task
getent group hr >/dev/null || groupadd hr
for u in alice bob intern; do
  id "$u" >/dev/null 2>&1 || useradd -m -s /bin/bash "$u"
done
usermod -aG hr alice
echo "Set lab passwords interactively: sudo passwd alice; sudo passwd bob; sudo passwd intern"
echo "Done. Remove NAT access and keep LNX01 on LAB-NET only."
