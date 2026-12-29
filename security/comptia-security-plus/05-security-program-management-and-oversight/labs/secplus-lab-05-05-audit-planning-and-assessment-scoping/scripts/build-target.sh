#!/usr/bin/env bash
# Build TARGET01 (Ubuntu Server 24.04) for lab 05-05: nginx + OpenSSH hardened per STD-003 LNX-01.
# Run on TARGET01 only, as root, while it still has temporary Internet access for apt.
set -euo pipefail
apt-get update -q
apt-get install -y -q nginx openssh-server
echo "Example Logistics customer portal (lab)" > /var/www/html/index.html
install -d /etc/ssh/sshd_config.d
cat > /etc/ssh/sshd_config.d/10-baseline.conf <<'CONF'
PermitRootLogin no
PasswordAuthentication no
CONF
sshd -t
systemctl restart ssh nginx
ss -tlnp | grep -E ':(22|80) '
