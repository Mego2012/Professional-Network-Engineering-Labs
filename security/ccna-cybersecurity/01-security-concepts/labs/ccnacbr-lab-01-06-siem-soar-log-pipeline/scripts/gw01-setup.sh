#!/usr/bin/env bash
# GW01 for lab ccnacbr-lab-01-06 (Ubuntu Server 24.04 LTS, run as root on the lab VM).
# Router + PAT + network sensor:
#   ens3 users  10.0.10.1/24 | ens4 SOC 10.0.50.1/24 | ens5 outside 203.0.113.2/24
# Zeek watches ens3 (inside, before NAT) and writes JSON; conntrack NEW events (the NAT table)
# are written to /var/log/conntrack-nat.log; the Wazuh agent ships both (gw01-agent-localfile.xml).
set -euo pipefail

sysctl -w net.ipv4.ip_forward=1
echo 'net.ipv4.ip_forward=1' > /etc/sysctl.d/90-lab0106.conf
ip route replace 198.51.100.0/24 via 203.0.113.80 dev ens5

apt-get update -q
apt-get install -y -q nftables conntrack chrony curl gnupg

cat > /etc/nftables.conf <<'NFT'
#!/usr/sbin/nft -f
flush ruleset
table ip nat {
  chain postrouting {
    type nat hook postrouting priority srcnat; policy accept;
    oifname "ens5" ip saddr 10.0.10.0/24 masquerade
  }
}
NFT
systemctl enable --now nftables
nft -f /etc/nftables.conf

# NAT/flow table log: one line per new connection with original and translated tuples.
cat > /etc/systemd/system/conntrack-log.service <<'UNIT'
[Unit]
Description=Log new conntrack (NAT) entries for lab 01-06
After=network-online.target
[Service]
ExecStart=/bin/sh -c 'exec /usr/sbin/conntrack -E -e NEW -o timestamp >> /var/log/conntrack-nat.log'
Restart=always
[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now conntrack-log

# Zeek from the openSUSE Build Service repository (official Zeek binary packages).
echo 'deb http://download.opensuse.org/repositories/security:/zeek/xUbuntu_24.04/ /' > /etc/apt/sources.list.d/zeek.list
curl -fsSL https://download.opensuse.org/repositories/security:zeek/xUbuntu_24.04/Release.key \
  | gpg --dearmor > /etc/apt/trusted.gpg.d/security_zeek.gpg
apt-get update -q
apt-get install -y -q zeek-lts
sed -i 's/^interface=.*/interface=ens3/' /opt/zeek/etc/node.cfg
grep -q 'json-logs' /opt/zeek/share/zeek/site/local.zeek || \
  echo '@load policy/tuning/json-logs.zeek' >> /opt/zeek/share/zeek/site/local.zeek
/opt/zeek/bin/zeekctl deploy

echo "GW01 ready. Next: install the Wazuh agent (WAZUH_MANAGER=10.0.50.10) and add gw01-agent-localfile.xml."
