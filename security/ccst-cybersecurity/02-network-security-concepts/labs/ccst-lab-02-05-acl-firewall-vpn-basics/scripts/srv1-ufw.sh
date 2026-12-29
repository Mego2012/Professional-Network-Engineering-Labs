#!/usr/bin/env bash
# Host-based stateful firewall on SRV1 (Ubuntu, ufw front end for nftables). Run as root.
# Defense in depth: even if a router ACL is wrong, SSH stays limited to the HQ server LAN and the branch admin PC.
set -euo pipefail
ufw --force reset
ufw default deny incoming
ufw default allow outgoing
ufw allow from 10.0.0.0/8 to any port 80,443 proto tcp comment 'web for all internal sites'
ufw allow from 10.0.120.0/24 to any port 22 proto tcp comment 'ssh from HQ server LAN'
ufw allow from 10.1.10.50 to any port 22 proto tcp comment 'ssh from branch admin PC'
ufw logging low
ufw --force enable
ufw status numbered verbose
