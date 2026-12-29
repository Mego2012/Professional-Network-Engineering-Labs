#!/usr/bin/env bash
# Build SRV-WEB01 for lab ccnacbr-lab-01-01 (Ubuntu Server 24.04 LTS, run as root, lab VM only).
# Installs one control per deployment type so the learner can inventory them:
#   network  : nftables host firewall
#   endpoint : ClamAV (signature AV), auditd (host telemetry), AppArmor (already enabled on Ubuntu)
#   app      : nginx access/error logs
#   logs     : rsyslog forwarding to LOG01 (agentless log collection)
#   container: Docker Engine with one non-root nginx container
set -euo pipefail

LOG01="${LOG01:-10.0.100.50}"

apt-get update -q
apt-get install -y -q nginx nftables clamav clamav-daemon auditd rsyslog docker.io

# Network layer: allow SSH only from LOG01 and the management subnet, HTTP from anywhere.
cat > /etc/nftables.conf <<'NFT'
#!/usr/sbin/nft -f
flush ruleset
table inet filter {
  chain input {
    type filter hook input priority 0; policy drop;
    ct state established,related accept
    iif lo accept
    ip protocol icmp accept
    tcp dport 22 ip saddr { 10.0.100.50, 10.0.99.0/24 } accept
    tcp dport { 80, 8080 } accept
    log prefix "nft-drop " counter drop
  }
}
NFT
systemctl enable --now nftables
nft -f /etc/nftables.conf

# Host hardening: SSH keys only, no root login (copy your LOG01 key with ssh-copy-id BEFORE this step).
cat > /etc/ssh/sshd_config.d/50-lab0101.conf <<'SSHD'
PasswordAuthentication no
PermitRootLogin no
SSHD
systemctl reload ssh

# Endpoint telemetry: audit changes to the web root and to sudoers.
cat > /etc/audit/rules.d/lab0101.rules <<'AUD'
-w /var/www/html -p wa -k webroot_change
-w /etc/sudoers -p wa -k sudoers_change
AUD
augenrules --load

# Signatures for ClamAV (needs Internet once; otherwise copy *.cvd files from another machine).
systemctl stop clamav-freshclam || true
freshclam || echo "freshclam failed: copy main.cvd/daily.cvd into /var/lib/clamav manually"
systemctl start clamav-freshclam || true

# Agentless log collection: forward everything to LOG01 over TCP 514.
echo "*.* @@${LOG01}:514" > /etc/rsyslog.d/90-forward-log01.conf
systemctl restart rsyslog

# Container: unprivileged nginx image listening on 8080, read-only root file system.
docker run -d --name web-ro --read-only --tmpfs /tmp -p 8080:8080 \
  --cap-drop ALL --security-opt no-new-privileges nginxinc/nginx-unprivileged:stable-alpine

echo "SRV-WEB01 built. Next: inventory the controls (lab Task 2)."
