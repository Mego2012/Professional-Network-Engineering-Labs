#!/usr/bin/env bash
# Security+ lab 01-01: implement four controls on SRV01 (Ubuntu Server 24.04).
# Lab-only: run on a disposable VM with console access. Creates the user hd1 with a locked password.
set -euo pipefail

[[ $EUID -eq 0 ]] || { echo "run as root" >&2; exit 1; }
apt-get install -y -qq nftables auditd sudo >/dev/null

# 1. Directive / deterring: login banner shown before SSH authentication
cat > /etc/issue.net <<'BANNER'
Authorised use only. Activity on this system is logged and monitored.
Corp Example Ltd - lab system.
BANNER
grep -q '^Banner /etc/issue.net' /etc/ssh/sshd_config || echo 'Banner /etc/issue.net' >> /etc/ssh/sshd_config
sshd -t && systemctl reload ssh

# 2. Preventive: host firewall, default drop, SSH only from the management network
mkdir -p /etc/nftables.d
cat > /etc/nftables.d/lab0101.nft <<'NFT'
table inet lab0101 {
    chain input {
        type filter hook input priority filter; policy drop;
        ct state established,related accept
        ct state invalid drop
        iif "lo" accept
        ip saddr 10.0.99.0/24 tcp dport 22 accept comment "management SSH"
        ip saddr 10.0.10.0/24 tcp dport 445 accept comment "users SMB"
        icmp type echo-request limit rate 5/second accept
        counter log prefix "lab0101-drop " drop
    }
}
NFT
nft -c -f /etc/nftables.d/lab0101.nft
nft -f /etc/nftables.d/lab0101.nft

# 3. Detective / accounting: audit writes and attribute changes in the share
mkdir -p /srv/share
echo '-w /srv/share -p wa -k share_change' > /etc/audit/rules.d/share.rules
augenrules --load >/dev/null

# 4. Preventive / least privilege: helpdesk may restart smbd only
getent group helpdesk >/dev/null || groupadd helpdesk
id hd1 >/dev/null 2>&1 || useradd -m -s /bin/bash -G helpdesk hd1
passwd -l hd1 >/dev/null
echo '%helpdesk ALL=(root) NOPASSWD: /usr/bin/systemctl restart smbd' > /etc/sudoers.d/helpdesk
chmod 0440 /etc/sudoers.d/helpdesk
visudo -cf /etc/sudoers.d/helpdesk

echo "Controls applied. Verify with: nft list ruleset; auditctl -l; sudo -l -U hd1; sshd -T | grep banner"
