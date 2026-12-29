#!/usr/bin/env bash
# Agentless posture check run from LOG01 over SSH (lab ccnacbr-lab-01-01).
# Nothing is installed on the target: the check uses the existing SSH service and standard commands.
# Usage: ./agentless-check.sh analyst@10.0.100.10
set -euo pipefail
target="${1:?usage: $0 user@host}"
# shellcheck disable=SC2029  # the command string is meant to run on the remote host
ssh -o BatchMode=yes "$target" '
  echo "host:            $(hostname)"
  echo "kernel:          $(uname -r)"
  echo "pending updates: $(apt list --upgradable 2>/dev/null | grep -c upgradable)"
  echo "nftables policy: $(sudo -n nft list chain inet filter input 2>/dev/null | grep -o "policy [a-z]*" || echo unknown)"
  echo "auditd:          $(systemctl is-active auditd)"
  echo "clamav db age:   $(stat -c %y /var/lib/clamav/daily.c?d 2>/dev/null | cut -d. -f1 || echo missing)"
  echo "listening:       $(ss -Htln | awk "{print \$4}" | sort -u | tr "\n" " ")"
'
